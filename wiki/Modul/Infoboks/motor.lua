-- Modul:Infoboks/motor
-- Malen kaller denne modulen én gang for hele infoboksen. Skjemaet bestemmer
-- hvilke felt boksen viser, og hvor den skal hente opplysninger som mangler.
local kjerne = require('Modul:WikidataKjerne')
local kilde = require('Modul:WikidataKjerne/kilde')
local utvalg = require('Modul:WikidataKjerne/utvalg')
local formater = require('Modul:WikidataKjerne/formater')
local liste = require('Modul:Infoboks/liste')
local kategori = require('Modul:WikidataKjerne/kategori')
local definisjon = require('Modul:WikidataKjerne/definisjon')
local person = require('Modul:Infoboks/felles/person')
local sted = require('Modul:Infoboks/felles/sted')
local kart = require('Modul:Infoboks/felles/kart')
local i18n = mw.loadJsonData('Modul:WikidataKjerne/data/i18n.json')

local p = {}

local BYGGERE = {}
for k, fn in pairs(person.byggere or {}) do BYGGERE[k] = fn end
for k, fn in pairs(sted.byggere or {}) do BYGGERE[k] = fn end

local BLOKK_ALIAS = {
	politiker = 'person_med_verv',
	['person med verv'] = 'person_med_verv',
}

local function erGyldigSkjemaTabell(t)
	return type(t) == 'table' and type(t.rader) == 'table'
end

local GLOBALE_PARAMETRE = {
	navn = true,
	qid = true,
	wikidata = true,
	referanser = true,
	kun_kildebelagt = true,
	uten_ref = true,
	blokker = true,
	bredde = true,
	kategorier = true,
}

local function kopierTabell(t)
	return mw.clone(t)
end

local function storForbokstav(s)
	if not s or s == '' then return s end
	return mw.ustring.upper(mw.ustring.sub(s, 1, 1)) .. mw.ustring.sub(s, 2)
end

local function settInnRader(listeRader, nyeRader, etterId, foranId, opprinnelse)
	local pos = #listeRader + 1
	if etterId then
		for i, r in ipairs(listeRader) do
			if r.id == etterId then
				pos = i + 1
				break
			end
		end
	elseif foranId then
		for i, r in ipairs(listeRader) do
			if r.id == foranId then
				pos = i
				break
			end
		end
	end
	for idx, r in ipairs(nyeRader) do
		local kopi = kopierTabell(r)
		kopi._opprinnelse = opprinnelse
		table.insert(listeRader, pos + idx - 1, kopi)
	end
end

-- Skjema for infoboksdefinisjonene (én modul per infoboks), kontrollert av Modul:WikidataKjerne/definisjon.
-- Rader med `bygger` lages av en byggefunksjon (felles/person, felles/sted) som selv bestemmer nøklene.
local LISTE_AV_TEKST = { liste = 'string', eller = 'string' }
local UTVALG_SKJEMA = {
	felt = {
		property = 'string', utenKvalifikator = 'string', hvor = 'table', velg = 'string|number|table', format = 'string',
		kilde = { verdier = { 'vis', 'krev', 'skjul' } }, navnPaa = LISTE_AV_TEKST,
		kvalifikatorer = LISTE_AV_TEKST, gruppenavn = 'table', grupper = 'string',
		gruppeRekkefolge = LISTE_AV_TEKST, maksKilder = 'number', konflikt = 'string',
		godtaSomevalue = 'boolean', rang = { verdier = { 'beste', 'alle' } }, sorter = 'table',
		fraKvalifikator = 'string', reserve = 'table',
		liste = { felt = { unik = 'boolean', vis = 'number', sorter = 'string', foretrukketForst = 'boolean', alltidListe = 'boolean' } },
	},
}
local KATEGORI_SKJEMA = {
	felt = {
		regel = 'string', fast = 'string', property = 'string', kvalifikator = 'string', kategoriEgenskap = LISTE_AV_TEKST,
		bareFor = LISTE_AV_TEKST, hvor = 'table', kart = 'table', kilde = 'string', maksDybde = 'number',
		mal = 'string', oppover = 'string|boolean|table', stoppVedForste = 'boolean', velg = 'string|number|table',
	},
}
local RAD_SKJEMA = {
	aapen = function(rad) return rad.bygger ~= nil end,
	felt = {
		id = 'string', label = 'string', flertall = 'string', overskrift = 'string', kunForNeste = 'boolean',
		param = LISTE_AV_TEKST, ekstraParam = LISTE_AV_TEKST, property = 'string', kilde = 'string',
		felt = { liste = { felt = { navn = 'string', alias = LISTE_AV_TEKST, label = 'string', wikidata = 'string|boolean' } } },
		wikidata = UTVALG_SKJEMA, kategori = KATEGORI_SKJEMA, bygger = 'string', maksKilder = 'number',
	},
}
local INFOBOKS_SKJEMA = {
	felt = {
		klasse = 'string', malNavn = 'string', arver = 'string', blpKrevKilde = 'boolean',
		bilde = { felt = { param = LISTE_AV_TEKST, property = 'string', hvor = 'table', tekst = LISTE_AV_TEKST, bredde = LISTE_AV_TEKST, alt = LISTE_AV_TEKST } },
		kart = { felt = {
			property = 'string', param = LISTE_AV_TEKST, lat = LISTE_AV_TEKST, lon = LISTE_AV_TEKST,
			bilde = LISTE_AV_TEKST, tekst = LISTE_AV_TEKST, zoom = LISTE_AV_TEKST, standardZoom = 'number',
		}, eller = 'boolean' },
		rader = { liste = RAD_SKJEMA },
		fjern = { liste = 'string' },
		leggTil = { liste = { felt = { etter = 'string', foran = 'string', rader = { liste = RAD_SKJEMA } } } },
		endre = { aapen = true },
		kategorier = { liste = KATEGORI_SKJEMA },
		ignorerParametre = { liste = 'string' },
	},
}
p.SKJEMA = INFOBOKS_SKJEMA

--- Bruk grunnskjemaet som utgangspunkt. Fjern, legg til og endre rader i den rekkefølgen.
local function arvInfoboks(resultat, raa, navn)
	resultat.klasse = raa.klasse or resultat.klasse
	resultat.malNavn = raa.malNavn or resultat.malNavn
	if raa.bilde then resultat.bilde = kopierTabell(raa.bilde) end
	if raa.kart ~= nil then resultat.kart = kopierTabell(raa.kart) end
	if raa.blpKrevKilde ~= nil then resultat.blpKrevKilde = raa.blpKrevKilde end

	-- 1. Fjern rader
	if raa.fjern then
		local fjernSett = {}
		for _, id in ipairs(raa.fjern) do fjernSett[id] = true end
		local behold = {}
		for _, r in ipairs(resultat.rader) do
			if not fjernSett[r.id] then table.insert(behold, r) end
		end
		resultat.rader = behold
	end

	-- 2. Legg til nye rader
	for _, blokk in ipairs(raa.leggTil or {}) do
		settInnRader(resultat.rader, blokk.rader or {}, blokk.etter, blokk.foran, navn)
	end

	-- 3. Endre eksisterende rader
	for id, endring in pairs(raa.endre or {}) do
		for _, r in ipairs(resultat.rader) do
			if r.id == id then
				for k, v in pairs(endring) do
					r[k] = kopierTabell(v)
				end
				r._opprinnelse = navn
			end
		end
	end

	-- 3b. Slå sammen frittstående kategoriregler og ignorerte parametre
	if raa.kategorier then
		resultat.kategorier = resultat.kategorier or {}
		for _, kr in ipairs(raa.kategorier) do
			table.insert(resultat.kategorier, kopierTabell(kr))
		end
	end
	if raa.ignorerParametre then
		resultat.ignorerParametre = resultat.ignorerParametre or {}
		for _, pn in ipairs(raa.ignorerParametre) do
			table.insert(resultat.ignorerParametre, pn)
		end
	end
	return resultat
end

local function rotInfoboks(raa, navn)
	local resultat = kopierTabell(raa)
	for _, r in ipairs(resultat.rader or {}) do
		r._opprinnelse = navn
	end
	return resultat
end

--- Henter skjemaet og legger til rader fra grunnskjemaet og eventuelle blokker.
-- Et skjema kan bare arve direkte fra ett annet skjema.
-- @return skjema, ugyldigeBlokker, problemer (liste med feil i skjemaet)
function p.losSkjema(navn, blokkerStr)
	local resultat, problemer = definisjon.last('Modul:Infoboks/', navn, {
		maksArv = 1,
		motor = 'Modul:Infoboks/motor',
		skjema = INFOBOKS_SKJEMA,
		rot = rotInfoboks,
		slaaSammen = arvInfoboks,
	})
	-- Formatnavn kontrolleres også (ukjente navn ville ellers stille falle tilbake til 'lenke')
	for i, r in ipairs(resultat.rader or {}) do
		local fmt = r.wikidata and r.wikidata.format
		if fmt and not formater.finn(fmt) then
			table.insert(problemer, navn .. ': rader[' .. i .. '] (' .. tostring(r.id) .. '): ukjent format «' .. fmt .. '»')
		end
	end

	-- 4. Sammensatte flerrolle-blokker (f.eks. |blokker = politiker, forfatter)
	local ugyldigeBlokker = {}
	if blokkerStr and blokkerStr ~= '' then
		local eksisterendeId = {}
		for _, r in ipairs(resultat.rader) do
			if r.id then eksisterendeId[r.id] = true end
		end
		-- Flytt eventuelle bunnelementer (person_slutt) til slutt etter blokker
		local sluttRad = nil
		for i = #resultat.rader, 1, -1 do
			if resultat.rader[i].id == 'person_slutt' then
				sluttRad = table.remove(resultat.rader, i)
				break
			end
		end

		for _, raaBlokk in ipairs(mw.text.split(blokkerStr, '%s*,%s*')) do
			local bNavn = mw.text.trim(raaBlokk)
			if bNavn ~= '' then
				local maalskjema = BLOKK_ALIAS[mw.ustring.lower(bNavn)] or bNavn
				local rensket = maalskjema:gsub('%s+', '_')
				local lovligNavn = rensket:match('^[A-Za-z0-9_]+$') ~= nil and rensket ~= 'motor' and rensket ~= 'liste'
				local ok, bSkjema, bProblemer = false, nil, nil
				if lovligNavn then
					ok, bSkjema, _, bProblemer = pcall(p.losSkjema, rensket, nil)
				end
				if ok and erGyldigSkjemaTabell(bSkjema) then
					for _, pr in ipairs(bProblemer or {}) do
						table.insert(problemer, pr)
					end
					local lagtTilOverskrift = false
					for _, r in ipairs(bSkjema.rader or {}) do
						if r.id ~= 'person_slutt' and (not r.id or not eksisterendeId[r.id]) then
							if not lagtTilOverskrift and not r.overskrift then
								local tittel = storForbokstav(bNavn)
								table.insert(resultat.rader, { overskrift = tittel, id = 'blokk_' .. rensket })
							end
							lagtTilOverskrift = true
							local rk = kopierTabell(r)
							rk._opprinnelse = rensket
							table.insert(resultat.rader, rk)
							if r.id then eksisterendeId[r.id] = true end
						end
					end
					if bSkjema.ignorerParametre then
						resultat.ignorerParametre = resultat.ignorerParametre or {}
						for _, pn in ipairs(bSkjema.ignorerParametre) do
							table.insert(resultat.ignorerParametre, pn)
						end
					end
				else
					table.insert(ugyldigeBlokker, bNavn)
				end
			end
		end

		if sluttRad then
			table.insert(resultat.rader, sluttRad)
		end
	end

	return resultat, ugyldigeBlokker, problemer
end

--- Leser innstillingene i malen og lar det som står i artikkelen, gå foran.
local function lesArgumenterEnPass(frame, skjema, oppskrift)
	local kjente, harVerv = {}, false
	for k, v in pairs(GLOBALE_PARAMETRE) do kjente[k] = v end
	if skjema.bilde then
		for _, pn in ipairs(type(skjema.bilde.param) == 'table' and skjema.bilde.param or { skjema.bilde.param }) do
			kjente[pn] = true
		end
		for _, pn in ipairs(type(skjema.bilde.tekst) == 'table' and skjema.bilde.tekst or { skjema.bilde.tekst }) do
			kjente[pn] = true
		end
		for _, pn in ipairs(type(skjema.bilde.bredde) == 'table' and skjema.bilde.bredde or { skjema.bilde.bredde }) do
			kjente[pn] = true
		end
		local altListe = skjema.bilde.alt or { 'alt' }
		for _, pn in ipairs(type(altListe) == 'table' and altListe or { altListe }) do
			kjente[pn] = true
		end
	end
	if skjema.kart then
		for _, pn in ipairs(kart.parametre(skjema.kart)) do kjente[pn] = true end
	end
	for _, rad in ipairs(skjema.rader or {}) do
		if rad.bygger == 'person.verv' then harVerv = true end
		local plist = type(rad.param) == 'table' and rad.param or (rad.param and { rad.param } or {})
		for _, pn in ipairs(plist) do
			kjente[pn] = true
		end
		local elist = type(rad.ekstraParam) == 'table' and rad.ekstraParam or (rad.ekstraParam and { rad.ekstraParam } or {})
		for _, pn in ipairs(elist) do
			kjente[pn] = true
		end
	end
	for _, pn in ipairs(skjema.ignorerParametre or {}) do
		kjente[pn] = true
	end

	local args, ukjente = definisjon.lesArgumenter(frame, { kunForelder = oppskrift, kjente = kjente })
	local varsler = {}
	for _, k in ipairs(ukjente) do
		local nr = k:match('^venstre(%d+)$')
		local fri = k:match('^høyre%d+$') or k:match('^dobbel%d+$') or k:match('^4rad%d+$')
			or (nr and args['høyre' .. nr])
		if not fri and not (harVerv and person.erVervfelt(k, args)) then table.insert(varsler, k) end
	end
	return args, varsler
end

local function foersteLokale(args, param)
	if not param then return nil end
	local listeParam = type(param) == 'table' and param or { param }
	for _, navn in ipairs(listeParam) do
		local v = args[navn]
		if v and v ~= '' then return v end
	end
	return nil
end

local function parseUtenRef(str)
	local sett = {}
	if not str or str == '' then return sett end
	for _, del in ipairs(mw.text.split(str, '%s*,%s*')) do
		local n = mw.ustring.lower(mw.text.trim(del))
		if n ~= '' then sett[n] = true end
	end
	return sett
end

local function normaliserSammenligning(s)
	if not s or s == '' then return '' end
	local t = tostring(s)
	t = t:gsub('\127\'"`UNIQ%-[^`]+`"\'\127', ' ')
	t = mw.text.decode(t)
	t = t:gsub('<ref[^>]*>.-</ref>', ' '):gsub('<ref[^/>]*/>', ' ')
	t = t:gsub('<[^>]+>', ' ')
	t = t:gsub('%[https?://[^%s%]]+%s+([^%]]+)%]', '%1')
	t = t:gsub('%[https?://([^%s%]]+)%]', '%1')
	t = t:gsub('https?://', '')
	t = t:gsub('%f[A-Za-z0-9]www%.', '')
	t = t:gsub('%[%[[^|%]]+|([^%]]+)%]%]', '%1'):gsub('[%[%]]', '')
	t = t:gsub("'''?", '')
	t = t:gsub('[%s%p]+', ' ')
	return mw.ustring.lower(mw.text.trim(t))
end

local function sammenlignMedWikidata(lokal, wdTekster, sporing)
	if not wdTekster or #wdTekster == 0 then return '' end
	sporing.lokalOgWikidata = true
	-- Unngå falske avvik når lokal verdi bruker maler ({{...}}) eller ekspanderte datomaler
	local rawStr = tostring(lokal)
	if rawStr:find('{{', 1, true)
		or rawStr:find('class="bday"', 1, true)
		or rawStr:find('class="dday"', 1, true)
		or rawStr:find('data-sort-value', 1, true) then
		return ''
	end
	local renLokal = normaliserSammenligning(lokal)
	if renLokal == '' then
		return ''
	end

	local foersteRenWd = nil
	local padLokal = ' ' .. renLokal .. ' '
	for _, wdTekst in ipairs(wdTekster) do
		local renWd = normaliserSammenligning(wdTekst)
		if renWd ~= '' then
			if not foersteRenWd then foersteRenWd = renWd end
			-- Eksakt treff eller utdypet lokal verdi på ordgrense (f.eks. «skien norge» inneholder «skien», men «12» matcher ikke «2»)
			if renLokal == renWd or padLokal:find(' ' .. renWd .. ' ', 1, true) ~= nil then
				if i18n.kategorier.samsvarMedWikidata and i18n.kategorier.samsvarMedWikidata ~= '' then
					sporing.samsvarMedWikidata = true
				end
				return '<span class="wd-alignment wd-alignment--samsvar wb-edithandle" title="Samsvarer med Wikidata">✓</span>'
			end
		end
	end

	if not foersteRenWd then return '' end
	sporing.avvikFraWikidata = true
	return '<span class="wd-alignment wd-alignment--avvik wb-edithandle" title="Avviker fra Wikidata: '
		.. mw.text.encode(foersteRenWd) .. '">≠</span>'
end

local STANDARD_BILDEBREDDE = '220px'

--- Gjør «250» om til «250px» (uten px tolker MediaWiki tallet som bildetekst, ikke størrelse).
-- Returnerer nil for verdier MediaWiki ikke forstår som størrelse.
local function normaliserBildebredde(b)
	if not b then return nil end
	local v = mw.text.trim(b):gsub('%s+', '')
	if v:match('^%d+$') or v:match('^x%d+$') or v:match('^%d+x%d+$') then
		return v .. 'px'
	end
	if v:match('^%d+px$') or v:match('^x%d+px$') or v:match('^%d+x%d+px$') then
		return v
	end
	if v == 'upright' or v:match('^upright=[%d%.]+$') then
		return v
	end
	return nil
end

local function renderBilde(tbl, skjema, ctx)
	local bKonf = skjema.bilde
	if not bKonf then return end
	local lokalBilde = foersteLokale(ctx.args, bKonf.param)
	if lokalBilde == 'uten' or lokalBilde == '-' then
		ctx.sporing.utenSkjuling = true
		return
	end

	local filnavn = lokalBilde
	if filnavn and not filnavn:find('%[%[') then
		filnavn = kjerne.rensFilnavn(filnavn)
	end
	local tekst = foersteLokale(ctx.args, bKonf.tekst)
	local raaBredde = foersteLokale(ctx.args, bKonf.bredde)
	local bredde = normaliserBildebredde(raaBredde)
	if raaBredde and not bredde and mw.addWarning then
		mw.addWarning(kjerne.formaterMal(i18n.advarsler.ugyldigVerdi, raaBredde, 'bildestørrelse', ctx.malNavn or ''))
	end
	bredde = bredde or STANDARD_BILDEBREDDE
	local alt = foersteLokale(ctx.args, bKonf.alt or { 'alt' })
	if alt then
		alt = mw.text.trim((alt:gsub('[|%[%]]', '')))
		if alt == '' then alt = nil end
	end

	local wdAlt
	if not filnavn and bKonf.property and ctx.qid and ctx.wikidataAktiv then
		local p18
		if bKonf.hvor then
			local gr = utvalg.utvalg(ctx.qid, {
				property = bKonf.property,
				hvor = bKonf.hvor,
				rang = 'alle',
				velg = 'beste',
				kilde = ctx.krevKildeAlle and 'krev' or 'vis',
			})
			p18 = gr[1] and gr[1].utsagn and gr[1].utsagn[1]
		else
			p18 = utvalg.foerste(ctx.qid, bKonf.property, ctx.krevKildeAlle)
		end
		local sv = p18 and kjerne.lesSnakVerdi(p18.mainsnak)
		if sv and sv.snaktype == 'value' and type(sv.verdi) == 'string' then
			local renFil = kjerne.rensFilnavn(sv.verdi)
			if renFil then
				filnavn = renFil
			end
			local prio = require('Modul:WikidataKjerne/sprak').prioritet
			local bestePrio, wdTekst = 99, nil
			for _, sn in ipairs(kjerne.kvalifikatorer(p18, 'P2096')) do
				local qv = kjerne.lesSnakVerdi(sn)
				local sp = qv.snaktype == 'value' and type(qv.verdi) == 'table' and prio[qv.verdi.language]
				if sp and sp < bestePrio and qv.verdi.text and qv.verdi.text ~= '' then
					wdTekst = qv.verdi.text
					bestePrio = sp
				end
			end
			-- Bildetekst fra Wikidata er ren tekst, ikke wikitekst
			if not tekst and wdTekst then tekst = mw.text.nowiki(wdTekst) end
			-- Wikidata har ingen egen alt-tekst. Bildeteksten vises allerede under bildet, og en
			-- skjermleser ville lest den to ganger. Navnet på elementet sier i stedet hva bildet viser.
			if renFil then
				wdAlt = kjerne.hentEtikettRen(ctx.qid) or (not tekst and wdTekst) or nil
			end
		end
	end

	if not filnavn then return end
	if not alt and wdAlt then
		alt = mw.text.trim((tostring(wdAlt):gsub('[\r\n]+', ' ')))
		alt = alt ~= '' and mw.text.nowiki(alt) or nil
	end
	local tr = tbl:tag('tr'):addClass('ib-bilde')
	local td = tr:tag('td'):addClass('ib-bilde-celle'):attr('colspan', 2)
	local filLenke = filnavn:find('%[%[') and filnavn
		or ('[[' .. require('Modul:WikidataKjerne/sprak').profil.fil .. ':' .. filnavn .. '|' .. bredde .. (alt and ('|alt=' .. alt) or '') .. ']]')
	td:wikitext(filLenke)
	if tekst and tekst ~= 'uten' and tekst ~= '-' then
		td:tag('div'):addClass('ib-bildetekst'):wikitext(tekst)
	end
end

local function renderRadHTML(tbl, r)
	-- r.klasse er en ekstra klasse på raden, f.eks. ib-verv-del for radene som hører til ett verv
	local sisteRad
	local function rad(klasse)
		sisteRad = tbl:tag('tr'):addClass(klasse)
		return sisteRad
	end
	if r.type == 'overskrift' or r.overskrift then
		local tr = rad('ib-seksjon')
		if r.id then tr:addClass('ib-rad--' .. r.id) end
		tr:tag('th'):addClass('ib-seksjon-celle'):attr('colspan', 2):wikitext(r.overskrift or r.innhold)
	elseif r.type == 'verv_hode' then
		rad('ib-verv-hode')
			:tag('th'):addClass('ib-verv-hode-celle'):attr('colspan', 2):attr('scope', 'colgroup'):wikitext(r.innhold)
	elseif r.type == 'verv_periode' then
		rad('ib-verv-periode')
			:tag('td'):addClass('ib-verv-periode-celle'):attr('colspan', 2):wikitext(r.innhold)
	elseif r.type == 'signatur' or r.type == 'vaapen' or r.type == 'slutt' or r.type == 'full' then
		local cls = 'ib-' .. (r.type == 'full' and 'rad-full' or r.type)
		rad(cls):tag('td'):addClass(cls .. '-celle'):attr('colspan', 2):wikitext(r.innhold)
	else
		local tr = rad('ib-rad')
		if r.id then tr:addClass('ib-rad--' .. r.id) end
		tr:tag('th'):addClass('ib-label'):attr('scope', 'row'):wikitext(r.label or '')
		tr:tag('td'):addClass('ib-data'):wikitext(r.innhold or '')
	end
	if r.klasse and sisteRad then sisteRad:addClass(r.klasse) end
end

local function renderFrieRader(tbl, args)
	local slots = {}
	for k, v in pairs(args) do
		local s = tostring(k)
		local n = s:match('^høyre(%d+)$')
		if n then
			table.insert(slots, { typ = 'par', n = tonumber(n), label = args['venstre' .. n] or '', innhold = v })
		else
			local d = s:match('^dobbel(%d+)$')
			if d then
				table.insert(slots, { typ = 'full', n = tonumber(d), innhold = v })
			else
				local f = s:match('^4rad(%d+)$')
				if f then
					table.insert(slots, { typ = 'full', n = tonumber(f), innhold = v })
				end
			end
		end
	end
	table.sort(slots, function(a, b)
		if a.n ~= b.n then return a.n < b.n end
		return a.typ < b.typ
	end)
	for _, sl in ipairs(slots) do
		if sl.typ == 'par' then
			renderRadHTML(tbl, { label = sl.label, innhold = sl.innhold, id = 'fri_' .. sl.n })
		else
			renderRadHTML(tbl, { type = 'full', innhold = sl.innhold, id = 'fri_full_' .. sl.n })
		end
	end
end

--- Flytter markører fra TemplateStyles og kategorilenker ut av tabellen før Parsoid leser den.
local function hoistStripOgKategorier(htmlStr)
	local hoisted = {}
	local clean = htmlStr:gsub('\127\'"`UNIQ%-%-templatestyles%-[^`]+`"\'\127', function(m)
		table.insert(hoisted, m)
		return ''
	end)
	clean = clean:gsub('%[%[Kategori:[^%]]+%]%]', function(cat)
		table.insert(hoisted, cat)
		return ''
	end)
	return clean, hoisted
end

--- Bygger én infoboks. Verdier som står i artikkelen, går foran Wikidata.
-- Oppgi enten navnet på skjemaet eller en ferdig oppskrift.
function p.tegn(frame, skjemaNavn, testOpt, oppskrift)
	local parent = frame:getParent()
	local pBlokker = parent and parent.args and parent.args.blokker and mw.text.trim(tostring(parent.args.blokker)) or ''
	local fBlokker = frame and frame.args and frame.args.blokker and mw.text.trim(tostring(frame.args.blokker)) or ''
	local blokkerStr = (pBlokker ~= '' and pBlokker) or (fBlokker ~= '' and fBlokker) or nil
	local skjema, ugyldigeBlokker, skjemaProblemer = oppskrift, {}, {}
	if not skjema then skjema, ugyldigeBlokker, skjemaProblemer = p.losSkjema(skjemaNavn, blokkerStr) end
	definisjon.advar(skjemaProblemer, 'Modul:Infoboks/' .. skjemaNavn)

	local args, ukjente = lesArgumenterEnPass(frame, skjema, oppskrift)
	local malNavn = skjema.malNavn or ('Infoboks ' .. skjemaNavn)
	local kandidat, qidInfo = definisjon.finnKandidat(frame, args)
	local qid = kandidat and kandidat.element
	local harEgendefinertQid = qidInfo.egendefinert
	if qidInfo.ugyldig and mw.addWarning then
		mw.addWarning(kjerne.formaterMal(i18n.advarsler.ugyldigVerdi, qidInfo.ugyldig, 'qid', malNavn))
	end

	local titleObj = mw.title.getCurrentTitle()
	local erArtikkel = (titleObj and titleObj.namespace == 0) or false
	local leserKategorierAktiv = erArtikkel and (not harEgendefinertQid) and (args.kategorier ~= 'nei')

	local sporing = {}
	local kategorier = {}
	local katSett = {}
	local function leggTilKat(navn)
		if not erArtikkel or not navn or navn == '' or katSett[navn] then return end
		katSett[navn] = true
		table.insert(kategorier, '[[Kategori:' .. navn .. ']]')
	end

	for _, b in ipairs(ugyldigeBlokker or {}) do
		if mw.addWarning then
			mw.addWarning(kjerne.formaterMal(i18n.advarsler.ugyldigVerdi, b, 'blokker', malNavn))
		end
	end

	local vedlikehold = kategori.vedlikeholdAktiv(testOpt and testOpt.kategoriPolicy)

	-- Ukjente parametre -> preview-advarsel + sporingskategori
	for _, up in ipairs(ukjente) do
		if mw.addWarning then
			mw.addWarning(kjerne.formaterMal(i18n.advarsler.ukjentParameter, up, malNavn))
		end
		if erArtikkel and vedlikehold then
			table.insert(kategorier, '[[Kategori:' .. kjerne.formaterMal(i18n.kategorier.ukjentParameter, malNavn) .. '|' .. up .. ']]')
		end
	end

	local wikidataAktiv = (args.wikidata ~= 'nei')
	if not wikidataAktiv then
		sporing.wikidataNei = true
	end
	local refAktiv = (args.referanser ~= 'nei')
	local utenRefSett = parseUtenRef(args.uten_ref)
	local erBLP = (qid and wikidataAktiv) and kjerne.erLevendePerson(qid, args) or false
	local krevKildeAlle = (args.kun_kildebelagt == 'ja') or (skjema.blpKrevKilde == true and erBLP)

	local function kanHaRef(radId, paramListe, ekstraNavn)
		if not refAktiv then return false end
		if radId and utenRefSett[mw.ustring.lower(radId)] then return false end
		for _, pn in ipairs(paramListe or {}) do
			if utenRefSett[mw.ustring.lower(pn)] then return false end
		end
		for _, en in ipairs(ekstraNavn or {}) do
			if utenRefSett[mw.ustring.lower(en)] then return false end
		end
		return true
	end

	local kildeKontekst = kilde.nyKontekst(qid, sporing)
	local ctx = {
		frame = frame,
		malNavn = malNavn,
		args = args,
		qid = qid,
		harEgendefinertQid = harEgendefinertQid,
		erArtikkel = erArtikkel,
		leserKategorierAktiv = leserKategorierAktiv,
		kategoriPolicy = testOpt and testOpt.kategoriPolicy or nil,
		datoLenke = testOpt and testOpt.datoLenke or nil,
		wikidataAktiv = wikidataAktiv,
		refAktiv = refAktiv,
		erBLP = erBLP,
		krevKildeBLP = krevKildeAlle,
		krevKildeAlle = krevKildeAlle,
		kanHaRef = kanHaRef,
		kildeKontekst = kildeKontekst,
		sporing = sporing,
		kategorier = {},
	}

	local tbl = mw.html.create('table'):addClass('infobox ib')
	if skjema.klasse then
		for cls in tostring(skjema.klasse):gmatch('%S+') do
			tbl:addClass('ib-' .. cls)
		end
	end
	if args.bredde == 'bred' then tbl:addClass('ib--bred')
	elseif args.bredde == 'ekstrabred' then tbl:addClass('ib--ekstrabred') end

	local tittelTekst = args.navn
	if not tittelTekst and qid and wikidataAktiv then
		local etikett = kjerne.hentEtikettRen(qid)
		tittelTekst = etikett and kjerne.rensTekst(etikett) or nil
	end
	if not tittelTekst then
		tittelTekst = kjerne.rensTekst(((titleObj and titleObj.text or ''):gsub('%s%(.*%)$', '')))
	end
	tbl:tag('tr'):tag('th'):attr('colspan', 2):addClass('ib-tittel'):wikitext(tittelTekst)

	renderBilde(tbl, skjema, ctx)

	local ventendeOverskrift = nil
	local function visRadMedOverskrift(r)
		if ventendeOverskrift and r.type ~= 'signatur' and r.type ~= 'vaapen' and r.type ~= 'slutt' then
			renderRadHTML(tbl, ventendeOverskrift)
			ventendeOverskrift = nil
		end
		renderRadHTML(tbl, r)
	end

	for _, rad in ipairs(skjema.rader or {}) do
		if rad.overskrift then
			ventendeOverskrift = {
				type = 'overskrift',
				overskrift = rad.overskrift,
				id = rad.id,
				kunForNeste = rad.kunForNeste,
			}
		else
			if rad.bygger and BYGGERE[rad.bygger] then
				local produserte = BYGGERE[rad.bygger](rad, ctx)
				for _, pr in ipairs(produserte or {}) do
					visRadMedOverskrift(pr)
				end
			else
				local lokal = foersteLokale(args, rad.param)
				if lokal == 'uten' or lokal == '-' then
					sporing.utenSkjuling = true
				elseif lokal then
					local badge = ''
					if rad.wikidata and qid and wikidataAktiv then
						-- Samme filtre og kildekrav gjelder også teksten i verktøytipset.
						local spec = kopierTabell(rad.wikidata)
						if krevKildeAlle then spec.kilde = 'krev' end
						local treff = utvalg.treff(kandidat, spec)
						if #treff == 0 and spec.reserve then
							spec = kopierTabell(spec.reserve)
							if krevKildeAlle then spec.kilde = 'krev' end
							treff = utvalg.treff(kandidat, spec)
						end
						local wdTekster = {}
						for _, fakta in ipairs(treff) do
							if #wdTekster >= 5 then break end
							if spec.fraKvalifikator then
								for _, sn in ipairs(kjerne.kvalifikatorer(fakta.utsagn, spec.fraKvalifikator)) do
									local fmt = formater.formaterSnak(sn, spec.format, { krevKilde = spec.kilde == 'krev' })
									if fmt and fmt.tekst then table.insert(wdTekster, fmt.tekst) end
								end
							else
								local fmt = formater.formaterUtsagn(fakta.utsagn, spec.format, { krevKilde = spec.kilde == 'krev' })
								if fmt and fmt.tekst then table.insert(wdTekster, fmt.tekst) end
							end
						end
						if #wdTekster > 0 then
							badge = sammenlignMedWikidata(lokal, wdTekster, sporing)
						end
					end
					visRadMedOverskrift({ id = rad.id, label = rad.label, innhold = lokal .. badge })
				elseif rad.wikidata and qid and wikidataAktiv then
					local spec = kopierTabell(rad.wikidata)
					local erKrev = (spec.kilde == 'krev') or krevKildeAlle
					local skjulRef = spec.kilde == 'skjul'
					if erKrev then spec.kilde = 'krev' end
					spec.sporing = sporing

					local treff = utvalg.treff(kandidat, spec)
					if #treff == 0 and spec.reserve then
						spec = kopierTabell(spec.reserve)
						erKrev = (spec.kilde == 'krev') or krevKildeAlle
						skjulRef = spec.kilde == 'skjul'
						if erKrev then spec.kilde = 'krev' end
						spec.sporing = sporing
						treff = utvalg.treff(kandidat, spec)
					end
					local formaterte = {}
					local brukteUtsagn = {}
					for _, fakta in ipairs(treff) do
						local s = fakta.utsagn
						if erBLP and (spec.kilde or 'vis') == 'vis' and not kilde.harGyldigKilde(s) then
							sporing.blpUtenKilde = true
						end
						local fmtOpt = {
							frame = frame,
							navnPaa = spec.navnPaa, krevKilde = erKrev,
							artikkelQid = qid,
							kvalifikatorer = spec.kvalifikatorer,
							datoLenke = ctx.datoLenke,
							sporing = sporing,
						}
						local elementer = {}
						if spec.fraKvalifikator then
							for _, sn in ipairs(kjerne.kvalifikatorer(s, spec.fraKvalifikator)) do
								local item = formater.formaterSnak(sn, spec.format, fmtOpt)
								if item then table.insert(elementer, item) end
							end
						else
							local item = formater.formaterUtsagn(s, spec.format, fmtOpt)
							if item then table.insert(elementer, item) end
						end
						for _, item in ipairs(elementer) do
							if fakta.feltgruppe and spec.gruppenavn and spec.gruppenavn[fakta.feltgruppe] then
								item.tekst = "'''" .. spec.gruppenavn[fakta.feltgruppe] .. ":''' " .. item.tekst
							end
							table.insert(formaterte, item)
							table.insert(brukteUtsagn, s)
						end
					end

					if #formaterte > 0 then
						if leserKategorierAktiv and rad.kategori then
							for _, katNavn in ipairs(kategori.losFraUtsagn(brukteUtsagn, rad.kategori, ctx.kategoriPolicy)) do
								table.insert(ctx.kategorier, katNavn)
							end
						end
						local plist = type(rad.param) == 'table' and rad.param or (rad.param and { rad.param } or {})
						local skalRef = not skjulRef and kanHaRef(rad.id, plist, { rad.label })
						local refFn = skalRef and function(s)
							return (kilde.lagRefTagger(frame, s, {
								qid = qid,
								pid = spec.property,
								maksKilder = spec.maksKilder or 1,
								kontekst = kildeKontekst,
							}))
						end or nil

						local listeOpt = kopierTabell(spec.liste or {})
						listeOpt.refFunksjon = refFn
						listeOpt.kildeScoreFn = kilde.besteScore
						local innhold = liste.bygg(formaterte, listeOpt)
						if innhold and innhold ~= '' then
							local etikett = (#formaterte > 1 and rad.flertall) and rad.flertall or rad.label
							visRadMedOverskrift({ id = rad.id, label = etikett, innhold = innhold })
						end
					end
				end
			end
			if ventendeOverskrift and ventendeOverskrift.kunForNeste then
				ventendeOverskrift = nil
			end
		end
	end

	ventendeOverskrift = nil
	if skjema.kart then
		for _, r in ipairs(kart.rader(skjema.kart, ctx)) do visRadMedOverskrift(r) end
	end

	renderFrieRader(tbl, args)

	if leserKategorierAktiv and skjema.kategorier then
		for _, katSpec in ipairs(skjema.kategorier) do
			if katSpec.fast and katSpec.fast ~= '' then
				if kategori.erRegelAktiv(katSpec.regel, ctx.kategoriPolicy) then
					table.insert(ctx.kategorier, (tostring(katSpec.fast):gsub('^Kategori:', '')))
				end
			elseif wikidataAktiv and qid then
				for _, katNavn in ipairs(kategori.losRegel(qid, katSpec, ctx.kategoriPolicy)) do
					table.insert(ctx.kategorier, katNavn)
				end
			end
		end
	end

	-- Samle sporingskategorier (kun i artikkelnavnerommet)
	for _, k in ipairs(ctx.kategorier) do
		local ren = k:match('^%[%[Kategori:([^%]]+)%]%]$') or k
		leggTilKat(ren)
	end
	-- Fast rekkefølge, så samme data alltid gir samme wikitekst
	local SPORINGSFLAGG = {
		'utenSkjuling', 'wikidataNei', 'historiskStedsnavn', 'tvetydigHistoriskStedsnavn', 'naakenUrl',
		'blpUtenKilde', 'lokalOgWikidata', 'avvikFraWikidata', 'samsvarMedWikidata', 'motstridendeWikidata',
	}
	for _, flagg in ipairs(SPORINGSFLAGG) do
		if vedlikehold and sporing[flagg] then leggTilKat(i18n.kategorier[flagg]) end
	end

	local tsTag = frame:extensionTag('templatestyles', '', { src = 'Modul:Infoboks/styles.css' })
	local tabellHtml, hoisted = hoistStripOgKategorier(tostring(tbl))
	return tsTag .. table.concat(hoisted) .. tabellHtml .. table.concat(kategorier)
end

--- Viser infoboksen. I en biografimal skriver du {{#invoke:Infoboks/motor|vis|biografi}}.
function p.vis(frame)
	local skjemaNavn = mw.text.trim(tostring(frame.args[1] or ''))
	return p.tegn(frame, skjemaNavn)
end

--- Finner parametrene som hører til raden. En rad kan ha flere felt, for eksempel
-- fødselsdato og fødested. Bruk rad.felt for å skille dem. Uten rad.felt tolker
-- vi navnene i rad.param som ulike navn på samme felt. Hvert navn i ekstraParam
-- gir et eget felt.
-- @return { { navn=, alias={}, label=, wikidata=pid|nil }, ... }
local function feltForRad(rad)
	local pid = rad.property or (rad.wikidata and (rad.wikidata.fraKvalifikator or rad.wikidata.property))
	local ut = {}
	if type(rad.felt) == 'table' then
		for _, f in ipairs(rad.felt) do
			table.insert(ut, {
				navn = f.navn,
				alias = f.alias or {},
				label = f.label or rad.label,
				wikidata = (f.wikidata == nil) and pid or (f.wikidata or nil),
			})
		end
	else
		local plist = type(rad.param) == 'table' and rad.param or (rad.param and { rad.param } or {})
		if plist[1] then
			local alias = {}
			for i = 2, #plist do table.insert(alias, plist[i]) end
			table.insert(ut, { navn = plist[1], alias = alias, label = rad.label, wikidata = pid })
		end
	end
	local elist = type(rad.ekstraParam) == 'table' and rad.ekstraParam or (rad.ekstraParam and { rad.ekstraParam } or {})
	local finnes = {}
	for _, f in ipairs(ut) do finnes[f.navn] = true end
	for _, pn in ipairs(elist) do
		if not finnes[pn] then
			table.insert(ut, { navn = pn, alias = {}, label = storForbokstav(pn), wikidata = nil })
		end
	end
	return ut
end

local function somListe(v)
	if v == nil then return {} end
	return type(v) == 'table' and v or { v }
end

--- Lager en oversikt over feltene i skjemaet til malens dokumentasjonsside.
function p.dok(frame, oppskrift)
	local skjemaNavn = mw.text.trim(tostring(frame.args[1] or ''))
	local skjema, problemer = oppskrift, {}
	if not skjema then local ignorer; skjema, ignorer, problemer = p.losSkjema(skjemaNavn, nil) end
	local kildevalg = { vis = 'Vis fotnote hvis mulig', krev = 'Kilde kreves', skjul = 'Skjul fotnoten' }
	local ut = {
		'Skriv inn en verdi i malen for å bruke den i stedet for opplysningen fra Wikidata. Skriv «uten» for å skjule feltet.',
		definisjon.dokProblemer(problemer) .. '{| class="wikitable sortable"',
		'! Parameter !! Andre navn !! Tekst i infoboksen !! Egenskap på Wikidata !! Kilder !! Skjema',
	}
	for _, rad in ipairs(skjema.rader or {}) do
		if not rad.overskrift then
			local kildeModus = rad.kilde or (rad.wikidata and rad.wikidata.kilde) or '–'
			for _, f in ipairs(feltForRad(rad)) do
				local aliasListe = {}
				for _, a in ipairs(f.alias) do table.insert(aliasListe, '<code>' .. a .. '</code>') end
				local wdCell = f.wikidata and ('[[d:Property:' .. f.wikidata .. '|' .. f.wikidata .. ']]') or '–'
				table.insert(ut, '|-\n| <code>' .. f.navn .. '</code> || '
					.. (#aliasListe > 0 and table.concat(aliasListe, ', ') or '–') .. ' || '
					.. (f.label or rad.id or '') .. ' || ' .. wdCell .. ' || ' .. (f.wikidata and (kildevalg[kildeModus] or kildeModus) or '–')
					.. ' || ' .. (rad._opprinnelse or (oppskrift and 'Oppskrift') or skjemaNavn))
			end
		end
	end
	if skjema.kart then
		local k = type(skjema.kart) == 'table' and skjema.kart or {}
		local navn = {}
		for _, pn in ipairs(kart.parametre(k)) do table.insert(navn, '<code>' .. pn .. '</code>') end
		local pid = k.property or 'P625'
		table.insert(ut, '|-\n| ' .. table.concat(navn, ', ') .. ' || – || Koordinater og kart || [[d:Property:'
			.. pid .. '|' .. pid .. ']] || ' .. kildevalg.vis .. ' || ' .. (oppskrift and 'Oppskrift' or skjemaNavn))
	end
	table.insert(ut, '|}')
	return table.concat(ut, '\n')
end

--- Lager tabellen som brukes til TemplateData. Hvert felt får ett hovednavn og
-- eventuelle alternative navn. To felt på samme rad får hver sin beskrivelse.
function p.templatedataData(skjemaNavn, oppskrift)
	local skjema = oppskrift or p.losSkjema(skjemaNavn, nil)
	local params = {}
	local order = {}
	local wdMaps = {}

	local function leggTilParam(navn, desc, typ, suggested, aliases, label)
		if not navn or params[navn] then return end
		params[navn] = {
			label = label or storForbokstav(navn),
			description = desc,
			type = typ or 'line',
		}
		if suggested then params[navn].suggestedvalues = suggested end
		if aliases and #aliases > 0 then params[navn].aliases = aliases end
		table.insert(order, navn)
	end

	local function hovedOgAlias(liste)
		local l = somListe(liste)
		local alias = {}
		for i = 2, #l do table.insert(alias, l[i]) end
		return l[1], alias
	end

	leggTilParam('navn', 'Skriv en overskrift hvis du vil bruke et annet navn enn det malen foreslår.', 'line', nil, nil)
	if skjema.bilde then
		local bHoved, bAlias = hovedOgAlias(skjema.bilde.param)
		leggTilParam(bHoved, 'Skriv filnavnet med eller uten «Fil:». La feltet stå tomt for å bruke bildet fra Wikidata (P18), eller skriv «uten» for å skjule bildet.', 'wiki-file-name', { 'uten' }, bAlias)
		if bHoved then wdMaps.P18 = bHoved end
		local tHoved, tAlias = hovedOgAlias(skjema.bilde.tekst)
		leggTilParam(tHoved, 'Skriv teksten som skal stå under bildet.', 'content', nil, tAlias)
		local sHoved, sAlias = hovedOgAlias(skjema.bilde.bredde)
		leggTilParam(sHoved, 'Oppgi bredden i piksler, for eksempel 250. Vanlig bredde er 220 piksler.', 'line', nil, sAlias)
		local aHoved, aAlias = hovedOgAlias(skjema.bilde.alt or { 'alt' })
		leggTilParam(aHoved, 'Beskriv det viktigste i bildet for lesere som ikke ser det.', 'line', nil, aAlias, 'Alt-tekst')
	end

	if skjema.kart then
		local k = type(skjema.kart) == 'table' and skjema.kart or {}
		local function navn(felt) return hovedOgAlias(k[felt] or kart.STANDARD[felt]) end
		local kHoved, kAlias = navn('param')
		leggTilParam(kHoved, 'La feltet stå tomt for å hente koordinatene fra Wikidata (' .. (k.property or 'P625') .. '). Skriv for eksempel «59.9133, 10.7389». Skriv «uten» for å skjule koordinatene.', 'line', { 'uten' }, kAlias, 'Koordinater')
		if kHoved then wdMaps[k.property or 'P625'] = kHoved end
		local latH, latA = navn('lat')
		leggTilParam(latH, 'Breddegrad som desimaltall. Bruk heller «koordinater».', 'number', nil, latA, 'Breddegrad')
		local lonH, lonA = navn('lon')
		leggTilParam(lonH, 'Lengdegrad som desimaltall. Bruk heller «koordinater».', 'number', nil, lonA, 'Lengdegrad')
		local bH, bA = navn('bilde')
		leggTilParam(bH, 'Filnavn på et eget kart. La feltet stå tomt for et interaktivt kart, eller skriv «nei» for å skjule kartet.', 'wiki-file-name', { 'nei' }, bA, 'Kart')
		local tH, tA = navn('tekst')
		leggTilParam(tH, 'Tekst under kartet.', 'content', nil, tA, 'Karttekst')
		local zH, zA = navn('zoom')
		leggTilParam(zH, 'Hvor nært det interaktive kartet skal vise, fra 0 (hele verden) til 18.', 'number', nil, zA, 'Zoom')
	end

	for _, rad in ipairs(skjema.rader or {}) do
		if not rad.overskrift then
			for _, f in ipairs(feltForRad(rad)) do
				local desc
				if f.wikidata then
					desc = 'La feltet stå tomt for å hente opplysningen fra Wikidata (' .. f.wikidata .. '). Skriv «uten» for å skjule feltet.'
					if not wdMaps[f.wikidata] then wdMaps[f.wikidata] = f.navn end
				else
					desc = 'Fyll ut feltet i artikkelen. Malen henter ikke denne opplysningen fra Wikidata.'
				end
				leggTilParam(f.navn, desc, 'line', f.wikidata and { 'uten' } or nil, f.alias, f.label and storForbokstav(f.label) or nil)
			end
		end
	end

	leggTilParam('blokker', 'Legg til felt for flere roller. Skill rollene med komma, for eksempel «politiker, forfatter».', 'line', { 'politiker', 'forfatter' }, nil, 'Flere roller')
	leggTilParam('bredde', 'Skriv «bred» eller «ekstrabred» hvis du trenger mer plass.', 'line', { 'bred', 'ekstrabred' }, nil, 'Bredde på infoboksen')
	leggTilParam('wikidata', 'Skriv «nei» hvis du vil fylle ut infoboksen selv.', 'line', { 'nei' }, nil, 'Hent opplysninger fra Wikidata')
	leggTilParam('kun_kildebelagt', 'Skriv «ja» for å utelate opplysninger fra Wikidata som mangler en brukbar kilde.', 'line', { 'ja' }, nil, 'Krev kilde')
	leggTilParam('referanser', 'Skriv «nei» for å skjule fotnoter fra Wikidata. Krav om kilde gjelder fortsatt.', 'line', { 'nei' }, nil, 'Vis fotnoter fra Wikidata')
	leggTilParam('uten_ref', 'Oppgi hvilke felt som skal vises uten fotnoter fra Wikidata. Skill navnene med komma.', 'line', nil, nil, 'Felt uten fotnoter')
	leggTilParam('kategorier', 'Skriv «nei» hvis infoboksen ikke skal legge artikkelen i kategorier automatisk.', 'line', { 'nei' }, nil, 'Legg til kategorier')
	leggTilParam('qid', 'La feltet stå tomt for å bruke elementet som er knyttet til siden. Du kan også oppgi en Q-ID, for eksempel Q585 for Oslo.', 'string', nil, nil, 'Wikidata-element')

	return {
		description = (skjema.malNavn or 'Infoboks') .. '. Malen henter opplysninger fra Wikidata for felt du lar stå tomme.',
		format = 'block',
		params = params,
		paramOrder = order,
		maps = { wikidata = wdMaps },
	}
end

return p
