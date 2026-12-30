-- Bearbeidet fra https://no.wikipedia.org/w/index.php?oldid=26097252 (CC BY-SA 4.0), se ATTRIBUTION.md
-- Modul:Datoside
-- Lager innhold til en datoside («19. februar 1983») ut fra Wikidata.
--
-- ListeriaBot vedlikeholder en dataside per dato, med én rad per Wikidata-klasse:
--   {{Wikidataindeks/v1|type=hendelser|gruppe=Q5|dato=1983-02-19|antall=1|liste=Q333@P39:P580}}
-- «Q333@P39:P580» betyr at datoen er kvalifikatoren P580 på et P39-utsagn.
-- Denne modulen klassifiserer elementene (Modul:Datoside/typer), fordeler dem
-- på seksjoner og lar en undermodul per type lage presentasjonen
-- (Modul:Datoside/person, /hendelse, /organisasjon, /annet).
--
-- Bruk: {{Datoside}} på siden «19. februar 1983» (eller en underside med det navnet)
-- Parametere:
--   dato      = datoen, som 1983-02-19 eller «19. februar 1983» (standard: sidenavnet)
--   data      = dataside (standard: Mal:Wikidataindeks/v1/dato/<ISO-dato>)
--   hendelser, fødsler, dødsfall, tiltredelser, priser, opprettet, verk, milepæler, annet
--             = manuelt innhold som vises først i seksjonen
--   utelat    = Q-ID-er som ikke skal vises
--   ramme     = nei for bare seksjonene (uten innledning, se også, referanser …)
--   navigasjon = nei for å skjule lenkene til dagen før og etter
--   kart      = nei for å skjule kartet over hendelser
--   fødekart  = ja for å vise kart over fødesteder og dødssteder
--   rediger   = ja for å vise redigeringslenkene til Wikidata
--   feilsøk   = ja for å se hvilken type hendelse modulen valgte for hvert treff
--   uke       = ja for å vise ukenummer (nei for å skjule fra 1973)
--   merkedager = nei for å skjule helligdager, primstav og merkedager fra Wikidata
--   utelat_hendelse = nøkkelen til en hendelse (Q…@P…) eller ID-en til ett bestemt utsagn
--   kun_kildebelagt = ja for å kreve kilde til hendelser fra Wikidata

local p = {}

local config = require('Modul:Datoside/typer')
local kalender = require('Modul:Datoside/kalender')

local DATA_PREFIX = 'Mal:Wikidataindeks/v1/dato/'
local kjerne = require('Modul:WikidataKjerne')
local dato = require('Modul:WikidataKjerne/dato')
local tidsutvalg = require('Modul:WikidataKjerne/tidsutvalg')
local kilde = require('Modul:WikidataKjerne/kilde')
local indeks = require('Modul:WikidataKjerne/dataside')
local kategori = require('Modul:WikidataKjerne/kategori')
local i18n = mw.loadJsonData('Modul:WikidataKjerne/data/i18n.json')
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
	local cache = {}
	return setmetatable({}, { __index = function(_, k)
		if cache[k] == nil then
			local v = frame.args[k]
			if (not v or trim(v) == '') and parent then v = parent.args[k] end
			if v then
				v = trim(v)
				if v == '' then v = nil end
			end
			cache[k] = (v == nil) and false or v
		end
		if cache[k] == false then return nil end
		return cache[k]
	end })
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

-- Hovedverdier går til første seksjon som passer. Kvalifikatordatoer vises
-- bare i seksjoner som eksplisitt lister dem («P39:P580» eller «P39:*»), så
-- ukjente kvalifikatorer ikke fyller sidene.
local function sectionFor(typ, kandidat)
	local key, main, qual = kandidat.sti, kandidat.egenskap, kandidat.kvalifikator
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
	for _, kandidat in ipairs(it.kandidater) do
		local key, main, qual = kandidat.sti, kandidat.egenskap, kandidat.kvalifikator
		if not qual then return true end
		for _, sec in ipairs(config.seksjoner) do
			if sec.egenskaper and (sec.egenskaper[key] or sec.egenskaper[main .. ':*']) then return true end
		end
	end
	return false
end

-- Merkedager fra Wikidata ------------------------------------------------------------

-- Henter årstall (med fortegn) fra første gyldige tidsverdi med minst årspresisjon.
local function aarFraEgenskaper(qid, props)
	for _, prop in ipairs(props) do
		for _, st in ipairs(kjerne.hentBesteUtsagn(qid, prop)) do
			local tv = valueOf(st.mainsnak)
			local d = dato.parsTid(tv)
			if d and d.presisjon >= 9 then
				return d.fKr and -d.aar or d.aar
			end
		end
	end
end

-- Utelater utsagn som gjelder et annet land enn Norge (P17/P3005) eller bare en del (P518).
local function erNorskEllerGenerellP837(st)
	local q = st.qualifiers
	if not q then return true end
	if q.P518 and #q.P518 > 0 then return false end
	for _, kp in ipairs({ 'P17', 'P3005' }) do
		if q[kp] then
			for _, snak in ipairs(q[kp]) do
				local v = valueOf(snak)
				if type(v) == 'table' and v.id and v.id ~= 'Q20' then
					return false
				end
			end
		end
	end
	return true
end

-- Leser ekstra merkedager fra den felles Listeria-siden (P837), uten å gjenta
-- helligdager eller primstavdager som allerede ligger i kalender.json.
local function hentWikidataMerkedager(y, m, d, cats)
	local side = config.merkedagside
	if not side or side == '' then return {} end
	local dagTittel = d .. '. ' .. MONTHS[m]
	local dagQid = kjerne.elementForTittel(dagTittel)
	if not dagQid then return {} end
	local res, feil = indeks.hent(side, { type = 'relasjon', egenskap = 'P837' })
	if not res then
		if feil and not feil:find('^fant ikke datasiden ') then
			cats[i18n.kategorier.indeksFeil] = true
		end
		return {}
	end
	if res.utdatert then cats[i18n.kategorier.indeksUtdatert] = true end
	local kjente = kalender.kjente(m, d)
	local funnet, sett = {}, {}
	for _, qid in ipairs(res.orden) do
		local it = res.elementer[qid]
		if it and it.grupper[dagQid] and not kjente.qid[qid] and not sett[qid] then
			local treff = false
			for _, st in ipairs(kjerne.hentBesteUtsagn(qid, 'P837')) do
				local v = valueOf(st.mainsnak)
				if type(v) == 'table' and v.id == dagQid and erNorskEllerGenerellP837(st) then
					treff = true
					break
				end
			end
			if treff then
				local fra = aarFraEgenskaper(qid, { 'P571', 'P580' })
				local til = aarFraEgenskaper(qid, { 'P576', 'P582' })
				if (not fra or y >= fra) and (not til or y <= til) then
					local sl = kjerne.hentSitelink(qid)
					if sl and not sl:match('^Wikipedia:') and not sl:match('^Mal:') and not sl:match('^Kategori:') then
						local t = mw.title.new(sl)
						if t and t.namespace == 0 and not kjente.titler[kjente.normal(sl)] then
							local etikett, spraak = kjerne.hentEtikettMedSpraak(qid)
							local vis = sl
							if etikett and etikett ~= '' and (spraak == 'nb' or spraak == 'no') then
								vis = kjerne.rensTekst(etikett)
							end
							if not kjente.titler[kjente.normal(vis)] then
								sett[qid] = true
								if vis ~= sl then
									funnet[#funnet + 1] = '[[' .. sl .. '|' .. vis .. ']]'
								else
									funnet[#funnet + 1] = '[[' .. sl .. ']]'
								end
							end
						end
					end
				end
			end
		end
	end
	return funnet
end

-- Hovedfunksjon ----------------------------------------------------------------------

--- Bygger siden for datoen i parameteren dato eller i sidetittelen. Leser listen fra
-- datasiden, sjekker datoene på Wikidata og legger inn manuell tekst først i hver del.
function p.side(frame)
	local args = getArgs(frame)
	local title = mw.title.getCurrentTitle()
	local y, m, d = parseDate(args.dato or title.subpageText)
	local pageErJuliansk = y and m and d and kalender.erJuliansk(y, m, d)
	local maksDag = y and m and dato.dagerIMaaned(y, m, pageErJuliansk)
	if not y or y < 1 or y > 9999 or not maksDag or d < 1 or d > maksDag or kalender.erHoppetOver(y, m, d) then
		return '<span class="error">Datoside: fant ikke datoen. Bruk parameteren dato=.</span>'
	end
	local iso = string.format('%04d-%02d-%02d', y, m, d)
	local dateText = d .. '. ' .. MONTHS[m] .. ' ' .. y
	local aarsdagTittel = d .. '. ' .. MONTHS[m]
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
	local prevLink = dayLink(kalender.skiftDag(y, m, d, -1))
	local nextLink = dayLink(kalender.skiftDag(y, m, d, 1))
	local showNav = args.navigasjon ~= 'nei'

	-- Innledning
	if showNav then
		out[#out + 1] = '<div class="datoside-navigasjon" style="text-align:center">← '
			.. prevLink .. " · '''" .. dateText .. "''' ([[" .. aarsdagTittel .. '|årsdag]]) · '
			.. nextLink .. ' →</div>'
	end
	if showFrame then
		local today = y < 2000 and '2000-01-01' or os.date('!%Y-%m-%d')
		local verb = (iso < today and 'var') or (iso == today and 'er') or 'blir'
		local weekday = '[[' .. kalender.ukedag(y, m, d, pageErJuliansk) .. ']]'
		local visUke = not pageErJuliansk and ((y >= 1973 and args.uke ~= 'nei') or args.uke == 'ja')
		if visUke then
			weekday = weekday .. ' i uke ' .. tostring(kalender.isoUke(y, m, d))
		end
		local dayNo = kalender.dagIAaret(y, m, d, pageErJuliansk)
		local left = kalender.dagerIAaret(y, pageErJuliansk) - dayNo
		local kalenderDel = ''
		if pageErJuliansk then
			kalenderDel = ' etter [[den julianske kalenderen]]'
		elseif y <= (config.kalenderLenkeTil or 1799) then
			kalenderDel = ' etter [[den gregorianske kalenderen]]'
		end
		local dagerTekst = (left == 1) and '1 dag' or (left .. ' dager')
		local intro = string.format(
			"'''%s''' %s en %s og den %d. dagen i [[%d]]%s, med %s igjen av året.",
			dateText, verb, weekday, dayNo, y, kalenderDel, dagerTekst)
		if args.merkedager ~= 'nei' then
			local md = kalender.merkedager(y, m, d, pageErJuliansk)
			local function lenkMerkedag(item)
				if item.lenke and item.lenke ~= item.navn then
					return '[[' .. item.lenke .. '|' .. item.navn .. ']]'
				elseif item.lenke then
					return '[[' .. item.navn .. ']]'
				end
				return item.navn
			end
			local harLokal = false
			if md.helligdager and #md.helligdager > 0 then
				harLokal = true
				local h = {}
				for _, item in ipairs(md.helligdager) do h[#h + 1] = lenkMerkedag(item) end
				intro = intro .. ' Dagen ' .. verb .. ' ' .. table.concat(h, ', ') .. '.'
			end
			if md.primstav and #md.primstav > 0 then
				harLokal = true
				local pr = {}
				for _, item in ipairs(md.primstav) do pr[#pr + 1] = lenkMerkedag(item) end
				intro = intro .. ' På [[primstaven]] er dagen merket som ' .. table.concat(pr, ', ') .. '.'
			end
			local wdMd = hentWikidataMerkedager(y, m, d, cats)
			if #wdMd > 0 then
				local ledetekst
				if harLokal then
					ledetekst = (#wdMd == 1) and ' Annen merkedag: ' or ' Andre merkedager: '
				else
					ledetekst = (#wdMd == 1) and ' Merkedag: ' or ' Merkedager: '
				end
				intro = intro .. ledetekst .. mw.text.listToText(wdMd, ', ', ' og ') .. '.'
			end
		end
		if not showNav then
			intro = intro .. " ''Se også [[" .. aarsdagTittel .. "]].''"
		end
		out[#out + 1] = intro
	end

	-- Data
	local dataPage = args.data
	if dataPage and not dataPage:find(':') then dataPage = DATA_PREFIX .. dataPage end
	dataPage = dataPage or (DATA_PREFIX .. iso)
	local sider = {}
	for side in dataPage:gmatch('[^,]+') do table.insert(sider, trim(side)) end
	local data, feil = indeks.hent(sider, { type = 'hendelser', dato = iso })
	if not data then
		out[#out + 1] = '<span class="error">Datoside: ' .. kjerne.rensTekst(feil) .. '.</span>'
		cats[i18n.kategorier.indeksFeil] = true
		data = { elementer = {}, orden = {} }
	elseif data.utdatert then
		cats[i18n.kategorier.indeksUtdatert] = true
	end
	local items, order = data.elementer, data.orden

	-- En lenke i brødteksten sier ingenting om hvilke hendelser den erstatter.
	local skjult = utvalg.unntak(args.utelat_hendelse)
	local excluded = {}
	for q in (args.utelat or ''):gmatch('[^,%s]+') do
		if q:match('^Q[1-9]%d*$') then
			excluded[q] = true
		else
			mw.addWarning('Bruk hele Q-ID-er i utelat. Oppgi enkelthendelser i utelat_hendelse.')
		end
	end

	-- Klassifiser og fordel på seksjoner
	local classify, resolveClass = makeClassifier()
	local filter = {
		dag = tidsutvalg.dag(iso),
		utelat = skjult,
		kalenderOpt = { godtaJuliansk = pageErJuliansk or (y >= 1582 and y <= 1918) },
	}
	local usikre, eksempel = 0, nil
	local bySection = {}
	local ignored, ignoredOrder = {}, {}
	for _, qid in ipairs(order) do
		local it = items[qid]
		-- Elementer som uansett ikke vises, skal ikke bruke klasseoppslag.
		local show = not excluded[qid] and canShow(it)
		local typ = show and classify(it.classes) or nil
		if show and not typ then
			typ = 'annet'
			cats[config.kategorier.uklassifisert] = true
		end
		local page = show and kjerne.hentSitelink(qid) or nil
		local skip = excluded[qid] or typ == 'utelat'
		if not skip then
			local info = { qid = qid, type = typ, classes = it.classes,
				label = show and label(qid) or qid, sitelink = page }
			for _, kandidat in ipairs(it.kandidater) do
				local prop = kandidat.sti
				local sec = sectionFor(typ, kandidat)
				if sec then
					local main, qual = kandidat.egenskap, kandidat.kvalifikator
					local personTreff
					local treff, antall = utvalg.treff(kandidat, {
						property = main, rang = 'alle', velg = 'alle',
						kilde = args.kun_kildebelagt == 'ja' and 'krev' or nil,
					}, filter)
					if antall > 0 then
						usikre, eksempel = usikre + antall, eksempel or qid
					end
					for _, fakta in ipairs(treff) do
						local st = fakta.utsagn
						local key = sec['nøkkel']
						bySection[key] = bySection[key] or {}
						-- Flere utsagn om samme fødsel eller dødsfall gir én linje.
						-- Andre hendelser kan ha ulike verv, land eller verdier.
						if personTreff then
							table.insert(personTreff.bidrag, st)
							if fakta.erJuliansk == pageErJuliansk then
								personTreff.erJuliansk = fakta.erJuliansk
							end
						else
							local e = { qid = qid, prop = prop, mainProp = main,
								qualProp = qual, st = st, item = info,
								erJuliansk = fakta.erJuliansk }
							if sec.modul == 'person' then
								personTreff = e
								e.bidrag = { st }
							end
							table.insert(bySection[key], e)
						end
					end
				else
					if not ignored[prop] then
						ignored[prop] = 0
						ignoredOrder[#ignoredOrder + 1] = kandidat
					end
					ignored[prop] = ignored[prop] + 1
				end
			end
		end
	end

	if usikre > 0 then
		mw.addWarning('Kunne ikke tidfeste ' .. usikre .. ' utsagn, blant annet på [[d:' .. eksempel .. ']].')
	end

	-- Kontekst til undermodulene
	local ctx = {
		frame = frame, args = args, iso = iso, year = y, month = m, day = d,
		dateText = dateText, months = MONTHS, maksNavn = config.maksNavn,
		label = label, linked = linked, erJuliansk = pageErJuliansk,
		valueOf = valueOf, fmtDate = fmtDate,
	}
	function ctx.kalenderMerke(e)
		if y >= 1582 and y <= 1918 and e.erJuliansk ~= nil and e.erJuliansk ~= pageErJuliansk then
			return e.erJuliansk and ' <small>(jul.)</small>' or ' <small>(greg.)</small>'
		end
		return ''
	end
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
	function ctx.qualifierConfig(key, main)
		return (config.kvalifikatorer or {})[key] or { tekst = (label(main) or key) .. ': $verdi' }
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
			for _, kandidat in ipairs(ignoredOrder) do
				local key, main, qual = kandidat.sti, kandidat.egenskap, kandidat.kvalifikator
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
		local aviser = config.aviser
		if aviser and y >= aviser.fra then
			local url = kjerne.formaterMal(aviser.url, (iso:gsub('-', '')))
			out[#out + 1] = '== ' .. aviser.overskrift .. ' ==\n* [' .. url .. ' '
				.. kjerne.formaterMal(aviser.tekst, dateText) .. ']'
		end
		if title.namespace == 0 then
			local mmdd = string.format('%02d-%02d', m, d)
			out[#out + 1] = '[[Kategori:' .. y .. '|' .. mmdd .. ']]'
			if config.hovedkategori and config.hovedkategori ~= '' then
				out[#out + 1] = '[[Kategori:' .. config.hovedkategori .. '|' .. iso .. ']]'
			end
		end
	end
	-- Alle kategoriene i cats er vedlikeholdskategorier. Årskategorien og hovedkategorien over gjelder
	-- selve datoen og står utenfor bryteren.
	if title.namespace == 0 and kategori.vedlikeholdAktiv() then
		-- Fast rekkefølge, så samme data alltid gir samme wikitekst (pairs har ingen bestemt rekkefølge)
		local sortert = {}
		for cat in pairs(cats) do sortert[#sortert + 1] = cat end
		table.sort(sortert)
		for _, cat in ipairs(sortert) do out[#out + 1] = '[[Kategori:' .. cat .. ']]' end
	end

	return table.concat(out, '\n\n')
end

return p
