-- Modul:Tabell/format/embete
-- Domenemodul for lister over innehavere av et embete (ordførere o.l.), brukt av definisjoner med
-- formater = 'embete'. Inneholder det som ikke kan sies med kolonner alene:
--   radkilder.dataside  hvilke personer og stillinger som gjelder (fra en ListeriaBot-dataside)
--   behandlere.perioder slår sammen påfølgende perioder, legger inn hull- og merknadsrader, antar sluttår
--   formatere            kommunenavn, livsdata (kjønn, født/død), parti
-- Erstatter logikken i Modul:Ordførerliste.
--
-- Datasiden kan ha to formater:
--   * Wikidataindeks v1 (anbefalt): én felles side for alle ordførerverv, for eksempel
--     Mal:Wikidataindeks/v1/P39/klasse/Q87008012. Vervet finnes via kommunens P1313.
--   * det gamle formatet til Mal:Ordførerliste/data ({{/radmal|kid=…|posisjoner=…|ordforere=…}}).
-- Uten data= brukes klassesiden når den finnes, ellers den gamle datasiden.

local M = {}

local kjerne = require('Modul:WikidataKjerne')
local dato = require('Modul:WikidataKjerne/dato')
local samling = require('Modul:WikidataKjerne/samling')
local i18n = mw.loadJsonData('Modul:WikidataKjerne/data/i18n.json')

local STANDARD_DATASIDE = 'Mal:Ordførerliste/data'
local KATEGORI = i18n.kategorier.ordforerlisteMangler
local KJOENN = {
	Q6581097 = '<span title="mann">♂</span>',
	Q6581072 = '<span title="kvinne">♀</span>',
}

-- Hjelpefunksjoner -----------------------------------------------------------------------------------

local function aarAv(tv)
	local d = tv and dato.parsTid(tv)
	if not d then return nil, nil end
	return (d.fKr and -d.aar or d.aar), d.presisjon
end

--- «1975», «1970-årene» eller «?» (for grovere presisjon).
local function aarTekst(tv)
	local aar, pres = aarAv(tv)
	if not aar then return nil end
	if pres < 9 then
		if pres == 8 then return (math.floor(aar / 10) * 10) .. '-årene' end
		return '?'
	end
	return tostring(aar)
end

local utvalg = require('Modul:WikidataKjerne/utvalg')
local kilde = require('Modul:WikidataKjerne/kilde')
local function besteVerdi(qid, pid, krev)
	local st = utvalg.foerste(qid, pid, krev)
	return st and kjerne.snakVerdi(st.mainsnak) or nil
end

--- Død: en verdi eller «ukjent verdi» på P570 (Modul:Ordførerliste så bort fra «ukjent verdi»).
local function erDoed(qid)
	for _, st in ipairs(kjerne.hentBesteUtsagn(qid, 'P570')) do
		local t = st.mainsnak and st.mainsnak.snaktype
		if t == 'value' or t == 'somevalue' then return true end
	end
	return false
end

local function antatt(aar, grunn)
	return '<span class="wd-antatt" title="Sluttår mangler i Wikidata; antatt ut fra '
		.. grunn .. '">' .. aar .. '</span>'
end

local function kommuneNavn(qid)
	local lbl = kjerne.hentEtikettRen(qid) or qid
	local navn = lbl:find('kommune', 1, true) and lbl or (lbl .. ' kommune')
	local side = kjerne.hentSitelink(qid)
	if side then return '[[' .. side .. '|' .. kjerne.rensTekst(navn) .. ']]' end
	return kjerne.rensTekst(navn)
end

local function enhetsNavn(qid, format)
	if format == 'kommunenavn' then return kommuneNavn(qid) end
	return kjerne.hentLenke(qid) or qid
end

-- Formatere -------------------------------------------------------------------------------------------

M.kommunenavn = function(sn)
	local qid = kjerne.snakId(sn)
	return qid and kommuneNavn(qid) or nil
end

M.enhetsnavn = function(sn)
	local qid = kjerne.snakId(sn)
	return qid and (kjerne.hentLenke(qid) or qid) or nil
end

--- «♂ <small>f. 12. mai 1944, Oslo. d. 3. mars 2020, Bergen</small>» for personen i snaken.
M.livsdata = function(sn, opt)
	local krev = opt and opt.krevKilde
	local qid = kjerne.snakId(sn)
	if not qid then return nil end
	local deler = {}
	local kjoenn = KJOENN[kjerne.snakId((utvalg.foerste(qid, 'P21', krev) or {}).mainsnak)]
	if kjoenn then table.insert(deler, kjoenn) end
	local liv = {}
	local function del(prefiks, datoPid, stedPid)
		local tv = besteVerdi(qid, datoPid, krev)
		local d = type(tv) == 'table' and dato.formaterTid(tv, { lenke = false }) or nil
		local stedQ = kjerne.snakId((utvalg.foerste(qid, stedPid, krev) or {}).mainsnak)
		local sted = stedQ and kjerne.hentLenke(stedQ) or nil
		if d and sted then
			table.insert(liv, prefiks .. ' ' .. d .. ', ' .. sted)
		elseif d then
			table.insert(liv, prefiks .. ' ' .. d)
		elseif sted then
			table.insert(liv, prefiks .. ' i ' .. sted)
		end
	end
	del('f.', 'P569', 'P19')
	del('d.', 'P570', 'P20')
	if #liv > 0 then table.insert(deler, '<small>' .. table.concat(liv, '. ') .. '</small>') end
	return #deler > 0 and table.concat(deler, ' ') or nil
end

local fargeCache = {}
local function partifarge(qid)
	if not qid then return nil end
	if fargeCache[qid] == nil then
		local v = besteVerdi(qid, 'P465')
		fargeCache[qid] = (type(v) == 'string' and v:match('^%x%x%x%x%x%x$')) and ('#' .. v) or false
	end
	return fargeCache[qid] or nil
end

-- Radkilder -------------------------------------------------------------------------------------------

M.radkilder = {}

local function idListe(s)
	if s == nil then return nil end
	local ut, sett = {}, {}
	for q in s:gmatch('[^,%s]+') do
		if not q:match('^Q[1-9]%d*$') then return nil end
		if not sett[q] then sett[q] = true; table.insert(ut, q) end
	end
	return ut
end

--- Leser den gamle ordførerlisten for kommunen kid. Gir en liste over personer og
-- et filter for vervene deres, eller nil hvis kommunen mangler.
local function embeter(side, kid)
	local rader, feil = require('Modul:WikidataKjerne/dataside').rader(side, '/radmal')
	if not rader then return nil, feil end
	local funnet
	for _, rad in ipairs(rader) do
		if rad.kid == kid then
			local personer, verv = idListe(rad.ordforere), idListe(rad.posisjoner)
			if not personer or not verv or #verv == 0 then
				return nil, 'mangelfull rad for ' .. kid
			elseif funnet then
				return nil, 'flere rader for ' .. kid
			else
				funnet = { elementer = personer, hvor = { verdi = verv } }
			end
		end
	end
	return funnet
end

--- Embetene for enheten (f.eks. P1313 for ordførerverv, P2388 for organisasjonsledelse).
local function vervFor(kid, pid)
	local ut, sett = {}, {}
	for _, st in ipairs(kjerne.hentBesteUtsagn(kid, pid)) do
		local q = kjerne.snakId(st.mainsnak)
		if q and not sett[q] then sett[q] = true; table.insert(ut, q) end
	end
	return ut
end

local function sideliste(data)
	local sider = {}
	for side in data:gmatch('[^,]+') do table.insert(sider, mw.text.trim(side)) end
	return sider
end

local function erIndeks(side)
	local t = mw.title.new(side)
	local tekst = t and t:getContent()
	return tekst ~= nil and tekst:find('{{%s*[Ww]ikidataindeks/v1%s*|') ~= nil
end

--- Leser personene for vervene fra Wikidataindeks v1. Hver gruppe er ett verv.
local function fraIndeks(sider, verv, ctx)
	local dataside = require('Modul:WikidataKjerne/dataside')
	local personer, sett = {}, {}
	for _, v in ipairs(verv) do
		local indeks, feil = dataside.hent(sider, { type = 'relasjon', gruppe = v, egenskap = 'P39' })
		if not indeks then return nil, feil end
		if indeks.utdatert then ctx.kategori(i18n.kategorier.indeksUtdatert, true) end
		for _, id in ipairs(indeks.orden) do
			local grupper = indeks.elementer[id].grupper[v]
			if grupper and grupper.P39 and not sett[id] then
				sett[id] = true
				table.insert(personer, id)
			end
		end
	end
	return { elementer = personer, hvor = { verdi = verv } }
end

--- Personene og stillingene for et embete eller en kommune, fra en dataside som ListeriaBot
-- vedlikeholder eller direkte fra |elementer=.
-- Uten rader.vervEgenskap tolkes ctx.qid direkte som selve embetet (f.eks. Q2334076).
M.radkilder.dataside = function(ctx)
	local raderKonf = ctx.def.rader or {}
	local vervPid = raderKonf.vervEgenskap
	if not vervPid and ctx.args.vervEgenskap and ctx.args.vervEgenskap:match('^P[1-9]%d*$') then
		vervPid = ctx.args.vervEgenskap
	end
	local erKommune = (raderKonf.enhetsformat == 'kommunenavn')
	local prefiks = erKommune and 'Ordførerliste: ' or 'Embetsliste: '

	if ctx.args.elementer and mw.text.trim(ctx.args.elementer) ~= '' then
		local verv = vervPid and vervFor(ctx.qid, vervPid) or { ctx.qid }
		if #verv == 0 then
			ctx.kategori(KATEGORI)
			return nil, prefiks .. 'enheten mangler koblet verv (' .. vervPid .. ') på Wikidata.'
		end
		local personer = idListe(ctx.args.elementer)
		if not personer then
			return nil, prefiks .. 'ugyldig Q-ID i elementer.'
		end
		return { elementer = personer, hvor = { verdi = verv } }
	end

	local side, sider = ctx.args.data, nil
	if not side then
		local verv = vervPid and vervFor(ctx.qid, vervPid) or { ctx.qid }
		for _, v in ipairs(verv) do
			for _, k in ipairs(samling.klassesider(v, 'P39')) do
				if not side and samling.finnes(k) then side = k end
			end
		end
		if not side then
			for _, v in ipairs(verv) do
				local enkel = 'Mal:Wikidataindeks/v1/P39/' .. v
				if not side and samling.finnes(enkel) then side = enkel end
			end
		end
		side = side or raderKonf.standardDataside
	end
	if not side then
		ctx.kategori(KATEGORI)
		return nil, prefiks .. 'fant ingen dataside for ' .. ctx.qid .. '. Oppgi data= eller elementer=.'
	end
	local res, feil
	sider = sideliste(side)
	if erIndeks(sider[1]) then
		local verv = vervPid and vervFor(ctx.qid, vervPid) or { ctx.qid }
		if #verv == 0 then
			feil = erKommune and 'kommunen mangler ordførerverv (P1313) på Wikidata'
				or ('enheten mangler koblet verv (' .. vervPid .. ') på Wikidata')
		else
			res, feil = fraIndeks(sider, verv, ctx)
		end
	elseif raderKonf.standardDataside then
		res, feil = embeter(side, ctx.qid)
	else
		feil = 'fant ikke lesbar Wikidataindeks v1 på ' .. side
	end
	if res then return res end
	ctx.kategori(KATEGORI)
	if feil then return nil, prefiks .. kjerne.rensTekst(feil) .. '.' end
	return nil, prefiks .. 'ingen data for ' .. ctx.qid .. ' – leste [[' .. side .. ']]'
end

-- Behandlere ------------------------------------------------------------------------------------------

M.behandlere = {}

local function leggTilPartier(maal, liste)
	for _, q in ipairs(liste) do
		local finnes = false
		for _, x in ipairs(maal) do if x == q then finnes = true end end
		if not finnes then table.insert(maal, q) end
	end
end

--- Partiet i perioden: kvalifikator P4100/P102, ellers personens parti hvis det er entydig.
local function partierFor(rad, krev)
	local q = kjerne.kvalifikatorIder(rad.utsagn, { 'P4100', 'P102' })[1]
	if q then return { q } end
	local partier = kjerne.hentBesteUtsagn(rad.element, 'P102')
	if #partier == 1 and (not krev or kilde.harGyldigKilde(partier[1])) then
		local id = kjerne.snakId(partier[1].mainsnak)
		if id then return { id } end
	end
	return {}
end

local function partiFelt(partier)
	if #partier == 0 then return nil end
	local lenker = {}
	for _, q in ipairs(partier) do table.insert(lenker, kjerne.hentLenke(q) or q) end
	local farge = partifarge(partier[1])
	return { tekst = table.concat(lenker, ' / '), css = farge and { ['border-left'] = '5px solid ' .. farge } or nil }
end

--- Slår sammen perioder, lager periodetekst, hullrader, merknadsrader og sporingskategori.
-- Radene kommer sortert etter startdato (P580) fra motoren; rader uten startdato kommer sist.
M.behandlere.perioder = function(rader, ctx)
	local kid = ctx.qid
	local raderKonf = ctx.def.rader or {}
	local erKommune = (raderKonf.enhetsformat == 'kommunenavn')
	local antaSlutt = (raderKonf.antaSlutt ~= false)
	local enhet = function(q) return enhetsNavn(q, raderKonf.enhetsformat) end
	local daterte, udaterte = {}, {}
	for _, r in ipairs(rader) do
		local perioden = {
			rad = r, qid = r.element,
			start = kjerne.kvalifikatorVerdi(r.utsagn, 'P580'),
			slutt = kjerne.kvalifikatorVerdi(r.utsagn, 'P582'),
			partier = partierFor(r, ctx.krevKilde), antall = 1,
			utsagnListe = { r.utsagn },
		}
		if aarAv(perioden.start) then table.insert(daterte, perioden) else table.insert(udaterte, perioden) end
	end

	-- Påfølgende perioder for samme person slås sammen (manglende sluttdato regnes som sammenhengende)
	local samlet = {}
	for _, t in ipairs(daterte) do
		local forrige = samlet[#samlet]
		local fs, ts = aarAv(forrige and forrige.slutt), aarAv(t.start)
		if forrige and forrige.qid == t.qid and ts and (not fs or ts - fs <= 1) then
			forrige.slutt = t.slutt
			forrige.antall = forrige.antall + 1
			table.insert(forrige.utsagnListe, t.rad.utsagn)
			leggTilPartier(forrige.partier, t.partier)
		else
			table.insert(samlet, t)
		end
	end
	-- Perioder uten startdato: én rad per person
	local enkle, perPerson = {}, {}
	for _, t in ipairs(udaterte) do
		if perPerson[t.qid] then
			table.insert(perPerson[t.qid].utsagnListe, t.rad.utsagn)
			leggTilPartier(perPerson[t.qid].partier, t.partier)
		else
			perPerson[t.qid] = t
			table.insert(enkle, t)
		end
	end

	local opploest = nil
	for _, st in ipairs(kjerne.hentBesteUtsagn(kid, 'P576')) do
		if not ctx.krevKilde or kilde.harGyldigKilde(st) then
			opploest = opploest or aarAv(kjerne.snakVerdi(st.mainsnak))
		end
	end
	local mangler = false
	local grunner, grunnSett = {}, {}
	local function antattUtFra(aar, grunn)
		if not grunnSett[grunn] then grunnSett[grunn] = true; table.insert(grunner, grunn) end
		mangler = true
		return antatt(aar, grunn)
	end
	local ut = {}
	local opprettet = aarTekst(besteVerdi(kid, 'P571', ctx.krevKilde))
	if opprettet then
		table.insert(ut, { merknad = enhet(kid) .. ' ble opprettet ' .. opprettet })
	end

	-- Tidsmerknader fra |merknader= (f.eks. «1941–1945: NS-oppnevnt ordfører»)
	local tidsmerknader = {}
	for _, tm in ipairs(ctx.tidsmerknader or {}) do table.insert(tidsmerknader, tm) end
	table.sort(tidsmerknader, function(a, b) return (a.aar or 0) < (b.aar or 0) end)
	local tmIdx = 1
	local function skytInnTidsmerknader(forAar)
		while tidsmerknader[tmIdx] and (not forAar or (tidsmerknader[tmIdx].aar or 0) <= forAar) do
			local tm = tidsmerknader[tmIdx]
			table.insert(ut, { merknad = tm.periode .. ': ' .. tm.tekst })
			tmIdx = tmIdx + 1
		end
	end

	local function rad(t, periode, sittende)
		local r = t.rad
		r.felt.periode = periode
		r.felt.parti = partiFelt(t.partier)
		if ctx.merknader then
			local startAar = aarAv(t.start)
			r.felt.merknad = ctx.merknader.hent(r, startAar and tostring(startAar) or nil, t.utsagnListe)
		end
		if sittende then r.klasse = 'wd-rad-sittende' end
		table.insert(ut, r)
	end

	for i, t in ipairs(samlet) do
		local denneStart = aarAv(t.start)
		if denneStart then skytInnTidsmerknader(denneStart - 1) end
		if i > 1 then
			local forrigeSlutt = aarAv(samlet[i - 1].slutt)
			if forrigeSlutt and denneStart and denneStart - forrigeSlutt > 1 then
				mangler = true
				table.insert(ut, { merknad = 'Mangler opplysninger i Wikidata (' .. forrigeSlutt .. '–' .. denneStart .. ')' })
			end
		end
		local s, e = aarTekst(t.start), aarTekst(t.slutt)
		local sittende = false
		if not e then
			local neste = samlet[i + 1]
			local doedsaar = erDoed(t.qid) and aarAv(besteVerdi(t.qid, 'P570', ctx.krevKilde)) or nil
			if not antaSlutt then
				e = '?'
				mangler = true
			elseif neste then
				local nesteStart = aarAv(neste.start)
				-- Perioden kan ikke ha vart lenger enn personen levde
				if doedsaar and nesteStart and doedsaar < nesteStart then
					e = antattUtFra(doedsaar, 'dødsåret')
				else
					e = antattUtFra(aarTekst(neste.start), 'neste periode')
				end
			elseif erDoed(t.qid) or ctx.krevKilde then
				e = '?'
				mangler = true
			elseif opploest then
				e = antattUtFra(opploest, erKommune and 'at kommunen ble avviklet' or 'at embetet ble avviklet')
			else
				e, sittende = '', true
			end
		end
		local periode = s .. '–' .. e
		if t.antall > 1 then
			periode = periode .. '<br><small>(' .. t.antall .. ' perioder)</small>'
		end
		rad(t, periode, sittende)
	end
	skytInnTidsmerknader(nil)
	for _, t in ipairs(enkle) do
		mangler = true
		rad(t, '?', false)
	end

	if opploest then
		local erstatning = kjerne.snakId((utvalg.foerste(kid, 'P1366', ctx.krevKilde) or {}).mainsnak)
		if erstatning then
			table.insert(ut, { merknad = enhet(kid) .. ' ble erstattet av ' .. enhet(erstatning) .. ' i ' .. opploest })
		else
			table.insert(ut, { merknad = enhet(kid) .. ' ble oppløst i ' .. opploest })
		end
	end

	if ctx.rediger then ctx.fotnote('Rettelser gjøres på personenes Wikidata-elementer (✎).') end
	if #grunner > 0 then
		local siste = table.remove(grunner)
		local liste = #grunner > 0 and (table.concat(grunner, ', ') .. ' eller ' .. siste) or siste
		ctx.fotnote('Stiplet understreking betyr at sluttåret mangler og er antatt ut fra ' .. liste .. '.')
	end
	if mangler then ctx.kategori(KATEGORI) end
	return ut
end

return M
