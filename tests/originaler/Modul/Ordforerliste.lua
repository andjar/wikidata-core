-- Modul:Ordførerliste
-- Lager en ordførerliste for en kommune ut fra Wikidata.
-- ListeriaBot vedlikeholder en dataside med én rad per kommune:
--   {{/radmal|kid=Q48723|posisjoner=Q65588825|ordforere=Q11995219 Q17119981 ...}}
-- Modulen finner riktig rad, henter alle P39-utsagn for ordførerne,
-- sorterer periodene og lager tabellen.
--
-- Bruk: {{Ordførerliste}} eller {{Ordførerliste|kommune=Q...}}
-- Parametere:
--   kommune = Q-ID for kommunen (standard: artikkelens eget Wikidata-element)
--   data    = navn på datasiden (standard: DATA_PAGE nedenfor)
--   rediger = nei for å skjule redigeringslenkene til Wikidata (standard: ja)
--   tittel  = nei for å skjule tabelltittelen (standard: ja)

local p = {}

local DATA_PAGE = 'Mal:Ordførerliste/data'
local CATEGORY = 'Ordførerlister med mangler i Wikidata'
local SITTING_BG = 'rgba(0, 160, 0, 0.12)' -- fungerer i både lys og mørk modus
local GENDER_SIGN = {
	Q6581097 = '<span title="mann">♂</span>',
	Q6581072 = '<span title="kvinne">♀</span>',
}

-- Hjelpefunksjoner -----------------------------------------------------------

local function getArgs(frame)
	local args = {}
	local parent = frame:getParent()
	if parent then
		for k, v in pairs(parent.args) do
			if v ~= '' then args[k] = v end
		end
	end
	for k, v in pairs(frame.args) do
		if v ~= '' then args[k] = v end
	end
	return args
end

local function splitIds(s)
	local list, seen = {}, {}
	for q in (s or ''):gmatch('Q%d+') do
		if not seen[q] then
			seen[q] = true
			list[#list + 1] = q
		end
	end
	return list
end

-- Finner raden for kommunen på datasiden, uavhengig av radmalens navn.
local function findRow(dataPage, kid)
	local title = mw.title.new(dataPage)
	local text = title and title:getContent()
	if not text then return nil, 'nodata' end
	local calls = 0
	for body in text:gmatch('{{[^{}|]-(|[^{}]-)}}') do
		calls = calls + 1
		local params = {}
		for part in body:gmatch('|([^|]*)') do
			local k, v = part:match('^%s*([^=]-)%s*=%s*(.-)%s*$')
			if k then params[k] = v end
		end
		if params.kid == kid then return params end
	end
	local info = string.format('leste [[%s]] (%d tegn, %d malkall; %s %s i teksten)',
		dataPage, #text, calls, kid, text:find(kid, 1, true) and 'finnes' or 'finnes ikke')
	return nil, 'norow', info
end

local function valueOf(snak)
	if snak and snak.snaktype == 'value' and snak.datavalue then
		return snak.datavalue.value
	end
end

local function qualValue(st, prop)
	local q = st.qualifiers and st.qualifiers[prop]
	return q and q[1] and valueOf(q[1])
end

local function best(qid, prop)
	local s = mw.wikibase.getBestStatements(qid, prop)[1]
	return s and valueOf(s.mainsnak)
end

-- Returnerer årstall (tall) og presisjon for en Wikidata-tidsverdi.
local function yearOf(tv)
	if not tv or not tv.time then return nil end
	local sign, digits = tv.time:match('^([+-])(%d+)')
	if not digits then return nil end
	local y = tonumber(digits)
	if sign == '-' then y = -y end
	return y, tv.precision
end

local function fmtYear(tv)
	local y, prec = yearOf(tv)
	if not y then return nil end
	if prec and prec < 9 then
		if prec == 8 then return (math.floor(y / 10) * 10) .. '-årene' end
		return '?'
	end
	return tostring(y)
end

-- Full dato etter presisjon: «12. mai 1944», «mai 1944» eller «1944».
local function fmtDate(tv)
	local y, prec = yearOf(tv)
	if not y then return nil end
	if prec and prec >= 10 and y > 0 then
		local m, d = tv.time:match('^[+-]%d+%-(%d%d)%-(%d%d)')
		local lang = mw.getContentLanguage()
		local ok, res
		if prec >= 11 and d ~= '00' then
			ok, res = pcall(lang.formatDate, lang, 'j. F Y', string.format('%04d-%s-%s', y, m, d))
		elseif m ~= '00' then
			ok, res = pcall(lang.formatDate, lang, 'F Y', string.format('%04d-%s-01', y, m))
		end
		if ok and res then return res end
	end
	return fmtYear(tv)
end

local labelCache = {}
local function label(id)
	if not id then return nil end
	if labelCache[id] == nil then
		labelCache[id] = mw.wikibase.getLabel(id) or false
	end
	return labelCache[id] or nil
end

local function linked(id)
	if not id then return nil end
	local lbl = label(id) or id
	local page = mw.wikibase.getSitelink(id)
	if page then
		return '[[' .. page .. '|' .. lbl .. ']]'
	end
	return lbl
end

-- «Sør-Aurdal» -> «Sør-Aurdal kommune», men ikke dobbelt.
local function kommuneName(id)
	local lbl = label(id) or id
	local name = lbl:find('kommune') and lbl or (lbl .. ' kommune')
	local page = mw.wikibase.getSitelink(id)
	if page then
		return '[[' .. page .. '|' .. name .. ']]'
	end
	return name
end

-- Partifarge fra P465 (sRGB-farge) på partielementet.
local colorCache = {}
local function partyColor(id)
	if not id then return nil end
	if colorCache[id] == nil then
		local v = best(id, 'P465')
		if type(v) == 'string' and v:match('^%x%x%x%x%x%x$') then
			colorCache[id] = '#' .. v
		else
			colorCache[id] = false
		end
	end
	return colorCache[id] or nil
end

local personCache = {}
local function person(qid)
	if personCache[qid] then return personCache[qid] end
	local d = { qid = qid }
	d.label = label(qid) or qid
	d.sitelink = mw.wikibase.getSitelink(qid)
	d.image = best(qid, 'P18')
	local g = best(qid, 'P21')
	d.gender = g and g.id
	d.born = best(qid, 'P569')
	d.died = best(qid, 'P570')
	local bp = best(qid, 'P19')
	d.birthPlace = bp and bp.id
	local dp = best(qid, 'P20')
	d.deathPlace = dp and dp.id
	-- Reserve for parti: kun hvis personen har ett entydig parti
	local parties = mw.wikibase.getBestStatements(qid, 'P102')
	if #parties == 1 then
		local v = valueOf(parties[1].mainsnak)
		d.party = v and v.id
	end
	personCache[qid] = d
	return d
end

local function addParties(target, list)
	for _, pid in ipairs(list) do
		local found = false
		for _, x in ipairs(target) do
			if x == pid then found = true end
		end
		if not found then target[#target + 1] = pid end
	end
end

-- Datainnsamling --------------------------------------------------------------

local function collectTerms(persons, positions)
	local posSet = {}
	for _, pid in ipairs(positions) do posSet[pid] = true end
	local terms = {}
	for _, qid in ipairs(persons) do
		for _, st in ipairs(mw.wikibase.getAllStatements(qid, 'P39')) do
			local v = valueOf(st.mainsnak)
			if st.rank ~= 'deprecated' and v and posSet[v.id] then
				local partyQ = qualValue(st, 'P4100') or qualValue(st, 'P102')
				local partyId = (partyQ and partyQ.id) or person(qid).party
				terms[#terms + 1] = {
					qid = qid,
					start = qualValue(st, 'P580'),
					stop = qualValue(st, 'P582'),
					parties = partyId and { partyId } or {},
					count = 1,
				}
			end
		end
	end
	return terms
end

local function sortTerms(terms)
	table.sort(terms, function(a, b)
		local ya, yb = yearOf(a.start), yearOf(b.start)
		if ya ~= yb then return ya < yb end
		local ta, tb = a.start.time, b.start.time
		if ta ~= tb then return ta < tb end
		return (yearOf(a.stop) or 9999) < (yearOf(b.stop) or 9999)
	end)
end

-- Slår sammen påfølgende perioder for samme person. Mangler forrige periode
-- sluttdato, regnes den som sammenhengende med neste.
local function mergeTerms(terms)
	local merged = {}
	for _, t in ipairs(terms) do
		local last = merged[#merged]
		local ls, ts = yearOf(last and last.stop), yearOf(t.start)
		if last and last.qid == t.qid and ts and (not ls or ts - ls <= 1) then
			last.stop = t.stop
			last.count = last.count + 1
			addParties(last.parties, t.parties)
		else
			merged[#merged + 1] = t
		end
	end
	return merged
end

-- Perioder uten startdato: én rad per person.
local function dedupeUndated(terms)
	local out, byQid = {}, {}
	for _, t in ipairs(terms) do
		local e = byQid[t.qid]
		if e then
			addParties(e.parties, t.parties)
		else
			byQid[t.qid] = t
			out[#out + 1] = t
		end
	end
	return out
end

-- Visning -------------------------------------------------------------------

local function message(text, addCat)
	local out = '<span class="error">' .. text .. '</span>'
	if addCat and mw.title.getCurrentTitle().namespace == 0 then
		out = out .. '[[Kategori:' .. CATEGORY .. ']]'
	end
	return out
end

local function inferred(text)
	return '<span style="border-bottom:1px dotted" title="Sluttår mangler i Wikidata; antatt ut fra neste periode">'
		.. text .. '</span>'
end

-- «f. 12. mai 1944, Oslo. d. 3. mars 2020, Bergen»
local function lifeText(pd)
	local parts = {}
	local function part(prefix, date, place)
		local d, pl = fmtDate(date), linked(place)
		if d and pl then
			parts[#parts + 1] = prefix .. ' ' .. d .. ', ' .. pl
		elseif d then
			parts[#parts + 1] = prefix .. ' ' .. d
		elseif pl then
			parts[#parts + 1] = prefix .. ' i ' .. pl
		end
	end
	part('f.', pd.born, pd.birthPlace)
	part('d.', pd.died, pd.deathPlace)
	return table.concat(parts, '. ')
end

function p.liste(frame)
	local args = getArgs(frame)
	local kid = args.kommune or mw.wikibase.getEntityIdForCurrentPage()
	if not kid then
		return message('Ordførerliste: fant ikke kommunens Wikidata-element. Bruk parameteren kommune=.', false)
	end

	local row, err, info = findRow(args.data or DATA_PAGE, kid)
	if not row then
		if err == 'nodata' then
			return message('Ordførerliste: fant ikke datasiden.', false)
		end
		return message('Ordførerliste: ingen ordførerdata for ' .. kid .. ' – ' .. (info or ''), true)
	end

	local showEdit = args.rediger ~= 'nei'

	local all = collectTerms(splitIds(row.ordforere), splitIds(row.posisjoner))
	local dated, undated = {}, {}
	for _, t in ipairs(all) do
		if yearOf(t.start) then
			dated[#dated + 1] = t
		else
			undated[#undated + 1] = t
		end
	end
	sortTerms(dated)
	dated = mergeTerms(dated)
	undated = dedupeUndated(undated)

	local showImage = false
	for _, t in ipairs(all) do
		if person(t.qid).image then showImage = true break end
	end
	local ncols = showImage and 4 or 3

	local missing, usedInferred = false, false
	local root = mw.html.create()
	local tbl = root:tag('table'):addClass('wikitable'):addClass('ordforerliste')

	if args.tittel ~= 'nei' then
		tbl:tag('caption'):wikitext('Ordførere i ' .. kommuneName(kid))
	end

	local function noteRow(text)
		tbl:tag('tr'):tag('td')
			:attr('colspan', ncols)
			:css('text-align', 'center')
			:css('font-style', 'italic')
			:wikitext(text)
	end

	-- Åpningsrad: når kommunen ble opprettet
	local inception = fmtYear(best(kid, 'P571'))
	if inception then
		noteRow(kommuneName(kid) .. ' ble opprettet ' .. inception)
	end

	local function renderRow(t, period, sitting)
		local pd = person(t.qid)
		local tr = tbl:tag('tr')
		if sitting then tr:css('background-color', SITTING_BG) end

		if showImage then
			tr:tag('td'):css('text-align', 'center')
				:wikitext(pd.image and ('[[Fil:' .. pd.image .. '|50x60px|' .. pd.label .. ']]') or '')
		end

		tr:tag('td')
			:css('text-align', 'center')
			:css('white-space', 'nowrap')
			:css('font-size', '125%')
			:wikitext(period)

		local name = pd.sitelink and ('[[' .. pd.sitelink .. '|' .. pd.label .. ']]') or pd.label
		if showEdit then
			name = name .. ' <small>[[d:' .. t.qid .. '|✎]]</small>'
		end
		local second = {}
		if GENDER_SIGN[pd.gender] then second[#second + 1] = GENDER_SIGN[pd.gender] end
		local life = lifeText(pd)
		if life ~= '' then second[#second + 1] = '<small>' .. life .. '</small>' end
		if #second > 0 then
			name = name .. '<br>' .. table.concat(second, ' ')
		end
		tr:tag('td'):css('text-align', 'center'):css('font-size', '125%'):wikitext(name)

		local plist = {}
		for _, pid in ipairs(t.parties) do plist[#plist + 1] = linked(pid) end
		local pcell = tr:tag('td'):wikitext(table.concat(plist, ' / '))
		local color = partyColor(t.parties[1])
		if color then
			pcell:css('border-left', '5px solid ' .. color)
		end
	end

	for i, t in ipairs(dated) do
		-- Hull mellom forrige og denne perioden?
		if i > 1 then
			local prevEnd = yearOf(dated[i - 1].stop)
			local curStart = yearOf(t.start)
			if prevEnd and curStart and curStart - prevEnd > 1 then
				missing = true
				noteRow('Mangler opplysninger i Wikidata (' .. prevEnd .. '–' .. curStart .. ')')
			end
		end

		local s = fmtYear(t.start)
		local e = fmtYear(t.stop)
		local sitting = false
		if not e then
			local nxt = dated[i + 1]
			if nxt then
				e = inferred(fmtYear(nxt.start))
				missing, usedInferred = true, true
			elseif person(t.qid).died then
				e = '?'
				missing = true
			else
				e = ''
				sitting = true
			end
		end
		local period = s .. '–' .. e
		if t.count > 1 then
			period = period .. '<br><small>(' .. t.count .. ' perioder)</small>'
		end
		renderRow(t, period, sitting)
	end

	-- Personer uten periodeopplysninger nederst i samme tabell
	for _, t in ipairs(undated) do
		missing = true
		renderRow(t, '?', false)
	end

	-- Avslutningsrad: når kommunen ble oppløst / erstattet
	local dissolved = fmtYear(best(kid, 'P576'))
	if dissolved then
		local repl = best(kid, 'P1366')
		if repl and repl.id then
			noteRow(kommuneName(kid) .. ' ble erstattet av ' .. kommuneName(repl.id) .. ' i ' .. dissolved)
		else
			noteRow(kommuneName(kid) .. ' ble oppløst i ' .. dissolved)
		end
	end

	local note = 'Kilde: [[d:' .. kid .. '|Wikidata]].'
	if showEdit then
		note = note .. ' Rettelser gjøres på personenes Wikidata-elementer (✎).'
	end
	if usedInferred then
		note = note .. ' Stiplet understreking betyr at sluttåret mangler og er antatt ut fra neste periode.'
	end
	root:tag('div'):css('font-size', '85%'):wikitext(note)

	local out = tostring(root)
	if missing and mw.title.getCurrentTitle().namespace == 0 then
		out = out .. '[[Kategori:' .. CATEGORY .. ']]'
	end
	return out
end

return p