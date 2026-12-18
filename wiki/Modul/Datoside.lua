-- Bearbeidet fra https://no.wikipedia.org/w/index.php?oldid=26097252 (CC BY-SA 4.0), se ATTRIBUTION.md
-- Modul:Datoside
-- Lager innhold til en datoside («19. februar 1983») ut fra Wikidata.
--
-- ListeriaBot vedlikeholder en dataside per dato, med én rad per Wikidata-klasse:
--   {{Datoside/radmal|kid=Q5|antall=9|liste=Q111@P569 Q222@P570 Q333@P39:P580 …}}
-- «Q333@P39:P580» betyr at datoen er kvalifikatoren P580 på et P39-utsagn.
-- Denne modulen klassifiserer elementene (Modul:Datoside/typer), fordeler dem
-- på seksjoner og lar en undermodul per type lage presentasjonen
-- (Modul:Datoside/person, /hendelse, /organisasjon, /annet).
--
-- Bruk: {{Datoside}} på siden «19. februar 1983» (eller en underside med det navnet)
-- Parametere:
--   dato      = datoen, som 1983-02-19 eller «19. februar 1983» (standard: sidenavnet)
--   data      = dataside (standard: Mal:Datoside/data/<ISO-dato>)
--   hendelser, fødsler, dødsfall, tiltredelser, priser, opprettet, verk, milepæler, annet
--             = manuelt innhold som vises først i seksjonen
--   utelat    = Q-ID-er som ikke skal vises
--   ramme     = nei for bare seksjonene (uten innledning, se også, referanser …)
--   navigasjon = nei for å skjule lenkene til dagen før og etter
--   kart      = nei for å skjule kartet over hendelser
--   fødekart  = ja for å vise kart over fødesteder og dødssteder
--   rediger   = ja for å vise redigeringslenkene til Wikidata
--   feilsøk   = ja for å se hvilken type hendelse modulen valgte for hvert treff
--   uke       = ja for å vise ukenummer
--   erstatning = eksplisitt for å beholde automatiske treff selv om teksten lenker til samme artikkel
--   utelat_hendelse = nøkkelen til en hendelse (Q…@P…) eller ID-en til ett bestemt utsagn
--   kun_kildebelagt = ja for å kreve kilde til hendelser fra Wikidata

local p = {}

local config = require('Modul:Datoside/typer')

local DATA_PREFIX = 'Mal:Datoside/data/'
local kjerne = require('Modul:WikidataKjerne')
local dato = require('Modul:WikidataKjerne/dato')
local kilde = require('Modul:WikidataKjerne/kilde')
local indeks = require('Modul:WikidataKjerne/dataside')
local MONTHS = mw.loadJsonData('Modul:WikidataKjerne/data/i18n.json').dato.maaneder
local MONTH_NUM = {}
for i, name in ipairs(MONTHS) do MONTH_NUM[name] = i end

-- Generelle hjelpefunksjoner ------------------------------------------------------

local function trim(s)
	return (s:gsub('^%s+', ''):gsub('%s+$', ''))
end

-- Parametere leses først når de brukes. Da blir <ref> i manuelt innhold
-- nummerert i samme rekkefølge som seksjonene vises.
local function getArgs(frame)
	local parent = frame:getParent()
	return setmetatable({}, { __index = function(t, k)
		local v = frame.args[k]
		if (not v or trim(v) == '') and parent then v = parent.args[k] end
		if v then
			v = trim(v)
			if v == '' then v = nil end
		end
		rawset(t, k, v or false)
		return v
	end })
end

local daysInMonth = dato.dagerIMaaned

-- Dagen før (delta = -1) eller etter (delta = 1).
local function shiftDay(y, m, d, delta)
	d = d + delta
	if d < 1 then
		m = m - 1
		if m < 1 then m = 12; y = y - 1 end
		d = daysInMonth(y, m)
	elseif d > daysInMonth(y, m) then
		d = 1
		m = m + 1
		if m > 12 then m = 1; y = y + 1 end
	end
	return y, m, d
end

local valueOf = kjerne.snakVerdi

local utvalg = require('Modul:WikidataKjerne/utvalg')

local function bestIds(qid, prop, krev)
	local out = {}
	for _, st in ipairs(kjerne.hentBesteUtsagn(qid, prop)) do
		local v = valueOf(st.mainsnak)
		if type(v) == 'table' and v.id and (not krev or kilde.harGyldigKilde(st)) then out[#out + 1] = v.id end
	end
	return out
end

local function label(id)
	return kjerne.rensTekst(kjerne.hentEtikettRen(id))
end

local function linked(id)
	return kjerne.hentLenke(id) or id
end

local function normTitle(t)
	t = trim(t:gsub('_', ' '):gsub('#.*$', ''))
	return mw.getContentLanguage():ucfirst(t)
end

-- Datoer ---------------------------------------------------------------------------

-- «1983-02-19» eller «19. februar 1983» -> 1983, 2, 19
local function parseDate(s)
	if not s then return nil end
	local y, m, d = s:match('^(%-?%d+)%-(%d%d)%-(%d%d)$')
	if y then return tonumber(y), tonumber(m), tonumber(d) end
	local dd, mon, yy = s:match('(%d+)%.%s*(%a+)%s+(%-?%d+)')
	if dd and MONTH_NUM[mon:lower()] then
		return tonumber(yy), MONTH_NUM[mon:lower()], tonumber(dd)
	end
end

local function fmtDate(tv)
	if tv and (tv.precision or 0) >= 9 then return dato.formaterTid(tv) end
end

-- Klassifisering ---------------------------------------------------------------------

-- Klassen får typen til nærmeste kjente klasse oppover i P279. Søket går nivå
-- for nivå og stopper ved første treff, så lange klassehierarkier ikke bruker
-- opp klasseoppslagene. «annet» brukes bare når ingenting annet passer.
local function makeClassifier()
	local budget = config.maksKlasseoppslag
	local rank = {}
	for i, t in ipairs(config.typer) do rank[t] = i end
	local cache, parentCache = {}, {}

	local function better(a, b)
		if a and (not b or rank[a] < rank[b]) then return a end
		return b
	end

	local function parentsOf(cls)
		if not parentCache[cls] then
			if budget <= 0 then return {} end
			budget = budget - 1
			parentCache[cls] = bestIds(cls, 'P279')
		end
		return parentCache[cls]
	end

	local function search(cls)
		local level, seen, fallback = { cls }, { [cls] = true }, nil
		for _ = 1, config.maksDybde do
			local nextLevel, found = {}, nil
			for _, c in ipairs(level) do
				for _, parent in ipairs(parentsOf(c)) do
					if not seen[parent] then
						seen[parent] = true
						local t = config.klasser[parent] or cache[parent]
						if t == 'annet' then
							fallback = t
						elseif t then
							found = better(t, found)
						else
							nextLevel[#nextLevel + 1] = parent
						end
					end
				end
			end
			if found then return found end
			if #nextLevel == 0 then break end
			level = nextLevel
		end
		return fallback
	end

	local function resolve(cls)
		if config.klasser[cls] then return config.klasser[cls] end
		if cache[cls] == nil then cache[cls] = search(cls) or false end
		return cache[cls] or nil
	end

	local function classify(classes)
		local found
		for _, cls in ipairs(classes) do found = better(resolve(cls), found) end
		return found
	end

	return classify, resolve
end

-- Data -----------------------------------------------------------------------------

local function isDate(v, iso)
	return type(v) == 'table' and (v.precision or 0) >= 11
		and (not v.calendarmodel or v.calendarmodel:match('/Q1985727$'))
		and dato.tilIso(v) == iso
end

-- «P39:P580» -> 'P39', 'P580';  «P569» -> 'P569', nil
local function splitKey(key)
	local main, qual = key:match('^(P%d+):(P%d+)$')
	if main then return main, qual end
	return key, nil
end

-- Utsagn med akkurat denne datoen (dagspresisjon), enten som hovedverdi
-- eller som kvalifikator. Et element kan f.eks. ha to stillinger fra samme dag.
local function findStatements(qid, key, iso)
	local main, qual = splitKey(key)
	local found = {}
	for _, st in ipairs(kjerne.hentAlleUtsagn(qid, main)) do
		if valueOf(st.mainsnak) ~= nil then
			if qual then
				for _, snak in ipairs((st.qualifiers and st.qualifiers[qual]) or {}) do
					if isDate(valueOf(snak), iso) then
						found[#found + 1] = st
						break
					end
				end
			elseif isDate(valueOf(st.mainsnak), iso) then
				found[#found + 1] = st
			end
		end
	end
	return found
end

-- Lenkemål som allerede finnes i teksten, så de ikke vises to ganger.
local function collectLinks(texts)
	local set = {}
	for _, text in ipairs(texts) do
		for target in (text or ''):gmatch('%[%[([^|%]]+)') do
			set[normTitle(target)] = true
		end
	end
	return set
end

-- Hovedverdier går til første seksjon som passer. Kvalifikatordatoer vises
-- bare i seksjoner som eksplisitt lister dem («P39:P580» eller «P39:*»), så
-- ukjente kvalifikatorer ikke fyller sidene.
local function sectionFor(typ, key)
	local main, qual = splitKey(key)
	for _, sec in ipairs(config.seksjoner) do
		local typeOk = not sec.typer or sec.typer[typ]
		local propOk
		if qual then
			propOk = sec.egenskaper and (sec.egenskaper[key] or sec.egenskaper[main .. ':*'])
		else
			propOk = not sec.egenskaper or sec.egenskaper[key]
		end
		if typeOk and propOk then return sec end
	end
end

-- Har elementet en dato som kan vises? Hovedverdier kan alltid vises, men
-- kvalifikatordatoer bare når en seksjon lister dem.
local function canShow(it)
	for _, key in ipairs(it.propOrder) do
		local main, qual = splitKey(key)
		if not qual then return true end
		for _, sec in ipairs(config.seksjoner) do
			if sec.egenskaper and (sec.egenskaper[key] or sec.egenskaper[main .. ':*']) then return true end
		end
	end
	return false
end

-- Hovedfunksjon ----------------------------------------------------------------------

--- Bygger siden for datoen i parameteren dato eller i sidetittelen. Leser listen fra
-- datasiden, sjekker datoene på Wikidata og legger inn manuell tekst først i hver del.
function p.side(frame)
	local args = getArgs(frame)
	local title = mw.title.getCurrentTitle()
	local y, m, d = parseDate(args.dato or title.subpageText)
	if not y or y < 1 or y > 9999 or not daysInMonth(y, m) or d < 1 or d > daysInMonth(y, m) then
		return '<span class="error">Datoside: fant ikke datoen. Bruk parameteren dato=.</span>'
	end
	local iso = string.format('%04d-%02d-%02d', y, m, d)
	local dateText = d .. '. ' .. MONTHS[m] .. ' ' .. y
	local showFrame = args.ramme ~= 'nei'
	local showEdit = args.rediger == 'ja'
	local cats = {}
	local out = {}

	-- Lenker til dagen før og etter. På en underside (testside) lenkes det
	-- til søsken-sider med samme prefiks, f.eks. Bruker:X/18. februar 1983.
	local prefix = title.prefixedText:sub(1, #title.prefixedText - #title.subpageText)
	local function dayLink(dy, dm, dd)
		local text = dd .. '. ' .. MONTHS[dm] .. ' ' .. dy
		if prefix == '' then return '[[' .. text .. ']]' end
		return '[[' .. prefix .. text .. '|' .. text .. ']]'
	end
	local prevLink = dayLink(shiftDay(y, m, d, -1))
	local nextLink = dayLink(shiftDay(y, m, d, 1))
	local showNav = args.navigasjon ~= 'nei'

	-- Innledning
	if showNav then
		out[#out + 1] = '<div class="datoside-navigasjon" style="text-align:center">← '
			.. prevLink .. " · '''" .. dateText .. "''' · " .. nextLink .. ' →</div>'
	end
	if showFrame then
		local lang = mw.getContentLanguage()
		local okW, weekday = pcall(lang.formatDate, lang, 'l', iso)
		local okZ, z = pcall(lang.formatDate, lang, 'z', iso)
		local okL, leap = pcall(lang.formatDate, lang, 'L', iso)
		local today = y < 2000 and '2000-01-01' or os.date('!%Y-%m-%d')
		local verb = (iso < today and 'var') or (iso == today and 'er') or 'blir'
		if okW and okZ and okL then
			weekday = '[[' .. weekday .. ']]'
			if args.uke == 'ja' then weekday = weekday .. ' i uke ' .. tostring(tonumber(lang:formatDate('W', iso))) end
			local dayNo = tonumber(z) + 1
			local left = (leap == '1' and 366 or 365) - dayNo
			out[#out + 1] = string.format(
				"'''%s''' %s en %s og den %d. dagen i [[%d]] etter [[den gregorianske kalenderen]]. "
				.. 'Det %s %d dager igjen av året.',
				dateText, verb, weekday, dayNo, y, verb, left)
		else
			out[#out + 1] = "'''" .. dateText .. "'''"
		end
	end

	-- Data
	local dataPage = args.data
	if dataPage and not dataPage:find(':') then dataPage = DATA_PREFIX .. dataPage end
	dataPage = dataPage or (DATA_PREFIX .. iso)
	local sider = {}
	for side in dataPage:gmatch('[^,]+') do table.insert(sider, trim(side)) end
	local items, order = indeks.les(sider, 'Datoside/radmal')
	if not items then
		out[#out + 1] = '<span class="error">Datoside: ' .. kjerne.rensTekst(order) .. '.</span>'
		items, order = {}, {}
	end

	-- Elementer som allerede er lenket i sidens kildetekst (også i manuelt
	-- innhold), og elementer som skal utelates
	local linkedSet = args.erstatning == 'eksplisitt' and {} or collectLinks({ title:getContent() })
	local skjult = {}
	for k in (args.utelat_hendelse or ''):gmatch('[^,%s]+') do skjult[k] = true end
	local excluded = {}
	for q in (args.utelat or ''):gmatch('Q%d+') do excluded[q] = true end

	-- Klassifiser og fordel på seksjoner
	local classify, resolveClass = makeClassifier()
	local bySection = {}
	local ignored, ignoredOrder = {}, {}
	for _, qid in ipairs(order) do
		local it = items[qid]
		-- Elementer som uansett ikke vises, skal ikke bruke klasseoppslag.
		local show = canShow(it)
		local typ = show and classify(it.classes) or nil
		if show and not typ then
			typ = 'annet'
			cats[config.kategorier.uklassifisert] = true
		end
		local page = show and kjerne.hentSitelink(qid) or nil
		local skip = excluded[qid] or typ == 'utelat' or (page and linkedSet[normTitle(page)])
		if not skip then
			local info = { qid = qid, type = typ, classes = it.classes,
				label = show and label(qid) or qid, sitelink = page }
			for _, prop in ipairs(it.propOrder) do
				local sec = sectionFor(typ, prop)
				if sec then
					local main, qual = splitKey(prop)
					local personTreff
					for _, st in ipairs(findStatements(qid, prop, iso)) do
						if not skjult[qid .. '@' .. prop] and not skjult[st.id]
							and (args.kun_kildebelagt ~= 'ja' or kilde.harGyldigKilde(st)) then
							local key = sec['nøkkel']
							bySection[key] = bySection[key] or {}
							-- Flere utsagn om samme fødsel eller dødsfall gir én linje.
							-- Andre hendelser kan ha ulike verv, land eller verdier.
							if personTreff then
								table.insert(personTreff.bidrag, st)
							else
								local e = { qid = qid, prop = prop, mainProp = main,
									qualProp = qual, st = st, item = info }
								if sec.modul == 'person' then
									personTreff = e
									e.bidrag = { st }
								end
								table.insert(bySection[key], e)
							end
						end
					end
				else
					if not ignored[prop] then
						ignored[prop] = 0
						ignoredOrder[#ignoredOrder + 1] = prop
					end
					ignored[prop] = ignored[prop] + 1
				end
			end
		end
	end

	-- Kontekst til undermodulene
	local ctx = {
		frame = frame, args = args, iso = iso, year = y, month = m, day = d,
		dateText = dateText, months = MONTHS, maksNavn = config.maksNavn,
		label = label, linked = linked,
		valueOf = valueOf, fmtDate = fmtDate,
	}
	local krev = args.kun_kildebelagt == 'ja'
	function ctx.best(qid, prop)
		local st = utvalg.foerste(qid, prop, krev)
		return st and valueOf(st.mainsnak)
	end
	function ctx.bestIds(qid, prop) return bestIds(qid, prop, krev) end
	function ctx.name(e, bold)
		local info = e.item
		local text = info.sitelink and ('[[' .. info.sitelink .. '|' .. info.label .. ']]') or info.label
		if bold then text = "'''" .. text .. "'''" end
		return text
	end
	function ctx.edit(e)
		if not showEdit then return '' end
		return ' <small>[[d:' .. e.qid .. '#' .. (e.mainProp or e.prop) .. '|✎]]</small>'
	end
	-- Oppsett for en kvalifikatordato, f.eks. «P39:P580».
	function ctx.qualifierConfig(key)
		return (config.kvalifikatorer or {})[key] or { tekst = (label(splitKey(key)) or key) .. ': $verdi' }
	end
	local referanser = kilde.nyKontekst()
	function ctx.refs(e, skrevet)
		local ut = {}
		local opt = { kontekst = referanser, qid = e.qid, pid = e.mainProp,
			maksKilder = 1, skrevet = skrevet or {} }
		for _, st in ipairs(e.bidrag or { e.st }) do
			ut[#ut + 1] = kilde.lagRefTagger(frame, st, opt)
		end
		return table.concat(ut)
	end
	function ctx.description(qid)
		if krev then return nil end
		local desc = kjerne.beskrivelse(qid)
		if not desc then cats[config.kategorier.utenBeskrivelse] = true end
		return kjerne.rensTekst(desc)
	end
	function ctx.phrase(prop)
		return config.egenskaper[prop] or label(prop) or prop
	end
	function ctx.sortByLabel(entries)
		table.sort(entries, function(a, b)
			if a.item.label ~= b.item.label then return a.item.label < b.item.label end
			return a.prop < b.prop
		end)
	end
	-- Koordinater for et element, eventuelt via sted (P276).
	function ctx.coords(qid, viaProps)
		local v = ctx.best(qid, 'P625')
		if type(v) == 'table' and v.latitude and (not v.globe or v.globe:match('Q2$')) then
			return v.latitude, v.longitude
		end
		for _, prop in ipairs(viaProps or {}) do
			for _, place in ipairs(ctx.bestIds(qid, prop)) do
				local pv = ctx.best(place, 'P625')
				if type(pv) == 'table' and pv.latitude and (not pv.globe or pv.globe:match('Q2$')) then
					return pv.latitude, pv.longitude, place
				end
			end
		end
	end
	-- Kart (Kartographer). features: { {lat=, lon=, title=, description=, symbol=, color=} }
	function ctx.map(features, opts)
		opts = opts or {}
		if #features == 0 then return '' end
		local geo = { type = 'FeatureCollection', features = {} }
		for _, f in ipairs(features) do
			table.insert(geo.features, {
				type = 'Feature',
				geometry = { type = 'Point', coordinates = { f.lon, f.lat } },
				properties = {
					title = f.title,
					description = f.description,
					['marker-symbol'] = f.symbol or '',
					['marker-color'] = f.color or '#d33',
					['marker-size'] = 'medium',
				},
			})
		end
		local attrs = {
			width = tostring(opts.width or 400),
			height = tostring(opts.height or 300),
			align = opts.align or 'right',
			text = opts.text,
		}
		if #features == 1 then
			attrs.latitude = tostring(features[1].lat)
			attrs.longitude = tostring(features[1].lon)
			attrs.zoom = tostring(opts.zoom or 5)
		end
		return frame:extensionTag('mapframe', mw.text.jsonEncode(geo), attrs)
	end

	-- Seksjoner
	for _, sec in ipairs(config.seksjoner) do
		local key = sec['nøkkel']
		local entries = bySection[key] or {}
		local parts = {}
		local manualText = args[key]
		if manualText then parts[#parts + 1] = manualText end
		if #entries > 0 then
			local ok, mod = pcall(require, 'Modul:Datoside/' .. sec.modul)
			if ok then
				parts[#parts + 1] = mod.render(entries, ctx, sec)
			else
				parts[#parts + 1] = '<span class="error">Datoside: fant ikke Modul:Datoside/'
					.. sec.modul .. '.</span>'
			end
		end
		if #parts > 0 then
			out[#out + 1] = '== ' .. sec.overskrift .. ' ==\n' .. table.concat(parts, '\n')
		end
	end

	-- Feilsøking: hvordan klassene ble klassifisert
	if args['feilsøk'] == 'ja' then
		local seen, lines = {}, {}
		for _, qid in ipairs(order) do
			for _, cls in ipairs(items[qid].classes) do
				if not seen[cls] then
					seen[cls] = true
					lines[#lines + 1] = '* [[d:' .. cls .. '|' .. (label(cls) or cls) .. ']] (' .. cls .. ') → '
						.. (resolveClass(cls) or "''uklassifisert''")
				end
			end
		end
		out[#out + 1] = '== Klassifisering (feilsøk) ==\n' .. table.concat(lines, '\n')
		if #ignoredOrder > 0 then
			local ign = {}
			for _, key in ipairs(ignoredOrder) do
				local main, qual = splitKey(key)
				local name = (label(main) or main) .. (qual and (' → ' .. (label(qual) or qual)) or '')
				ign[#ign + 1] = '* ' .. key .. ' (' .. name .. '): ' .. ignored[key]
			end
			out[#out + 1] = "'''Datoer som ikke vises (ingen seksjon i Modul:Datoside/typer):'''\n"
				.. table.concat(ign, '\n')
		end
	end

	-- Avslutning
	if showFrame then
		local refs = frame:expandTemplate{ title = 'Referanser' }
		out[#out + 1] = '== Referanser ==\n' .. refs
		if y >= 1763 then
			out[#out + 1] = '== Eksterne lenker ==\n* [https://www.nb.no/search?mediatype=aviser&fromDate='
				.. iso:gsub('-', '') .. '&toDate=' .. iso:gsub('-', '') .. ' Norske aviser fra ' .. dateText .. ']'
		end
		if title.namespace == 0 then
			out[#out + 1] = '[[Kategori:' .. y .. ']]'
		end
	end
	if title.namespace == 0 then
		-- Fast rekkefølge, så samme data alltid gir samme wikitekst (pairs har ingen bestemt rekkefølge)
		local sortert = {}
		for cat in pairs(cats) do sortert[#sortert + 1] = cat end
		table.sort(sortert)
		for _, cat in ipairs(sortert) do out[#out + 1] = '[[Kategori:' .. cat .. ']]' end
	end

	return table.concat(out, '\n\n')
end

return p
