-- Modul:Infoboks/felles/person
-- Rader som flere infobokser om personer bruker.
local kjerne = require('Modul:WikidataKjerne')
local dato = require('Modul:WikidataKjerne/dato')
local navn = require('Modul:WikidataKjerne/navn')
local kilde = require('Modul:WikidataKjerne/kilde')
local utvalg = require('Modul:WikidataKjerne/utvalg')
local kategori = require('Modul:WikidataKjerne/kategori')
local i18n = mw.loadJsonData('Modul:WikidataKjerne/data/i18n.json')

local p = {}

local function trimVerdi(v)
	if v == nil then return nil end
	local t = mw.text.trim(tostring(v))
	return t ~= '' and t or nil
end

local function foersteLokale(args, navneliste)
	for _, n in ipairs(navneliste or {}) do
		local v = trimVerdi(args[n])
		if v then return v end
	end
	return nil
end

local function hentBesteTidUtsagn(qid, pid, sporing, opt)
	opt = opt or {}
	local grupper = utvalg.utvalg(qid, {
		property = pid,
		velg = 'beste',
		kilde = opt.krevKilde and 'krev' or 'vis',
		godtaSomevalue = opt.godtaSomevalue,
		sporing = sporing,
	})
	local s = grupper[1] and grupper[1].utsagn and grupper[1].utsagn[1]
	if s then
		local sv = kjerne.lesSnakVerdi(s.mainsnak)
		if sv.snaktype == 'value' and type(sv.verdi) == 'table' and sv.verdi.time then
			return s, sv.verdi, 'value'
		elseif sv.snaktype == 'somevalue' then
			return s, nil, 'somevalue'
		end
	end
	return nil, nil, nil
end

local function hentStedTekst(qid, pid, refDatoKilder, ctx, lokalSted, ekstraRefNavn, overstyrTidVerdi, skjulWikidata)
	if lokalSted == 'uten' or lokalSted == '-' then
		ctx.sporing.utenSkjuling = true
		return nil, '', {}
	end
	if lokalSted then
		return lokalSted, '', {}
	end
	if skjulWikidata or not ctx.wikidataAktiv or not qid then
		return nil, '', {}
	end
	local erKrev = (ctx.krevKildeAlle == true)
	local grupper = utvalg.utvalg(qid, {
		property = pid,
		velg = 'beste',
		kilde = erKrev and 'krev' or 'vis',
		godtaSomevalue = true,
		sporing = ctx.sporing,
	})
	local s = grupper[1] and grupper[1].utsagn and grupper[1].utsagn[1]
	if not s then return nil, '', {} end
	if ctx.erBLP and not kilde.harGyldigKilde(s) then
		ctx.sporing.blpUtenKilde = true
	end
	local sv = kjerne.lesSnakVerdi(s.mainsnak)
	if sv.snaktype == 'somevalue' then
		return i18n.snaktype.somevalue, '', {}
	end
	if sv.snaktype ~= 'value' or type(sv.verdi) ~= 'table' or not sv.verdi.id then
		return nil, '', {}
	end
	local stedQid = sv.verdi.id
	local krav = erKrev and kilde.harGyldigKilde or nil
	local refDato = navn.referansedato(refDatoKilder, s, qid, kjerne, overstyrTidVerdi, krav)
	local histNavn, tvetydig = navn.navnPaa(stedQid, refDato, kjerne, krav)
	if tvetydig then
		ctx.sporing.tvetydigHistoriskStedsnavn = true
	elseif histNavn then
		ctx.sporing.historiskStedsnavn = true
	end
	local lenke = kjerne.hentLenke(stedQid, histNavn)
	if not lenke or lenke == '' then
		return nil, '', {}
	end
	local refStr, refNavn = '', {}
	if ctx.kanHaRef('sted_' .. pid, ekstraRefNavn) then
		refStr, refNavn = kilde.lagRefTagger(ctx.frame, s, {
			qid = qid,
			pid = pid,
			maksKilder = 1,
			kontekst = ctx.kildeKontekst,
		})
	end
	return lenke, refStr, refNavn
end

--- Viser fødselsdato, navnet på fødestedet da personen ble født, og eventuell alder.
local function byggFodt(rad, ctx)
	local args = ctx.args
	local qid = ctx.qid
	local lokalDato = foersteLokale(args, { 'født', 'fødselsdato' })
	local lokalSted = foersteLokale(args, { 'fsted', 'fødested' })
	local skjulDato = (lokalDato == 'uten' or lokalDato == '-')

	if skjulDato then
		ctx.sporing.utenSkjuling = true
		lokalDato = nil
	end

	local erKrev = (rad.kilde == 'krev') or (ctx.krevKildeAlle == true)
	local datoLenke = true
	if ctx.datoLenke ~= nil then datoLenke = ctx.datoLenke end

	local wdDatoStmt, wdDatoVerdi = nil, nil
	if qid and ctx.wikidataAktiv and not skjulDato and not lokalDato then
		wdDatoStmt, wdDatoVerdi = hentBesteTidUtsagn(qid, 'P569', ctx.sporing, { krevKilde = erKrev })
	end

	local datoTekst = lokalDato
	local ref1Str, ref1Navn = '', {}
	if not datoTekst and wdDatoVerdi then
		datoTekst = dato.medUsikkerhet(dato.formaterTid(wdDatoVerdi, { lenke = datoLenke }), wdDatoStmt)
		if ctx.erBLP and not kilde.harGyldigKilde(wdDatoStmt) then
			ctx.sporing.blpUtenKilde = true
		end
		if ctx.kanHaRef(rad.id, { 'født', 'fødselsdato', 'Født' }) then
			ref1Str, ref1Navn = kilde.lagRefTagger(ctx.frame, wdDatoStmt, {
				qid = qid,
				pid = 'P569',
				maksKilder = rad.maksKilder or 1,
				kontekst = ctx.kildeKontekst,
			})
		end
	end

	local overstyrTid = (lokalDato and dato.lokalTilTidVerdi(lokalDato)) or wdDatoVerdi
	local stedTekst, ref2Str, ref2Navn = hentStedTekst(
		qid, 'P19', { 'utsagn', 'P569' }, ctx, lokalSted, { 'fsted', 'fødested', 'Født' }, overstyrTid, skjulDato
	)

	-- Kategorier (kun hovednavnerom, uten overstyrt qid og når aktivert; følger lokal verdi når angitt)
	local erLevende = ctx.erBLP == true
	local leserKatOk = (ctx.leserKategorierAktiv ~= false) and ctx.erArtikkel and not ctx.harEgendefinertQid
	if leserKatOk and kategori.erRegelAktiv('foedslerOgDoedsfall', ctx.kategoriPolicy) and not skjulDato then
		local aar = nil
		if lokalDato then
			local lp = dato.parsLokalDato(lokalDato)
			if lp and not lp.fKr and not lp.upresis then aar = lp.aarTekst end
		elseif wdDatoVerdi and dato.harAarsPresisjon(wdDatoVerdi) then
			local wdAar = dato.hentAar(wdDatoVerdi)
			if wdAar and not wdAar:find('f%.Kr%.') then aar = wdAar end
		end
		if aar then
			table.insert(ctx.kategorier, kjerne.formaterMal(i18n.kategorier.foedslerAar, aar))
		end
		if erLevende and (datoTekst or wdDatoVerdi) then
			table.insert(ctx.kategorier, i18n.kategorier.levendePersoner)
		end
	end

	if not datoTekst and not stedTekst then
		return nil
	end

	-- Levende alder vises kun når personen faktisk vurderes som levende (< 115 år og uten dødsdato/somevalue)
	local alderTekst = ''
	if erLevende and not lokalDato and wdDatoVerdi then
		local alder = dato.beregnAlder(wdDatoVerdi, nil)
		if alder then
			alderTekst = ' ' .. kjerne.formaterMal(i18n.dato.alderAar, tostring(alder))
		end
	end

	-- Slå sammen identisk referanse for sammensatt dato + sted
	local sammensatt
	if datoTekst and stedTekst then
		if ref1Navn[1] and ref2Navn[1] and ref1Navn[1] == ref2Navn[1] then
			sammensatt = datoTekst .. ' i ' .. stedTekst .. alderTekst .. ref1Str
		else
			sammensatt = datoTekst .. ref1Str .. ' i ' .. stedTekst .. ref2Str .. alderTekst
		end
	elseif datoTekst then
		sammensatt = datoTekst .. alderTekst .. ref1Str
	else
		sammensatt = stedTekst .. ref2Str
	end

	return { { label = 'Født', innhold = sammensatt, id = 'foedt' } }
end

--- Viser dato, historisk stedsnavn, alder og dødsårsak på samme rad.
local function byggDod(rad, ctx)
	local args = ctx.args
	local qid = ctx.qid
	local lokalDato = foersteLokale(args, { 'død', 'dødsdato' })
	local lokalSted = foersteLokale(args, { 'dsted', 'dødssted' })
	local lokalAarsak = foersteLokale(args, { 'dødsårsak' })
	local skjulDato = (lokalDato == 'uten' or lokalDato == '-')

	if skjulDato then
		ctx.sporing.utenSkjuling = true
		lokalDato = nil
	end

	local erKrev = (rad.kilde == 'krev') or (ctx.krevKildeAlle == true)
	local datoLenke = true
	if ctx.datoLenke ~= nil then datoLenke = ctx.datoLenke end

	local wdDatoStmt, wdDatoVerdi, wdSnakType = nil, nil, nil
	if qid and ctx.wikidataAktiv and not skjulDato and not lokalDato then
		wdDatoStmt, wdDatoVerdi, wdSnakType = hentBesteTidUtsagn(qid, 'P570', ctx.sporing, { krevKilde = erKrev, godtaSomevalue = true })
	end

	local datoTekst = lokalDato
	local ref1Str, ref1Navn = '', {}
	if not datoTekst and wdDatoVerdi then
		datoTekst = dato.medUsikkerhet(dato.formaterTid(wdDatoVerdi, { lenke = datoLenke }), wdDatoStmt)
		if ctx.kanHaRef(rad.id, { 'død', 'dødsdato', 'Død' }) then
			ref1Str, ref1Navn = kilde.lagRefTagger(ctx.frame, wdDatoStmt, {
				qid = qid,
				pid = 'P570',
				maksKilder = rad.maksKilder or 1,
				kontekst = ctx.kildeKontekst,
			})
		end
	elseif not datoTekst and wdSnakType == 'somevalue' then
		datoTekst = i18n.snaktype.somevalue
	end

	local overstyrTid = (lokalDato and dato.lokalTilTidVerdi(lokalDato)) or wdDatoVerdi
	local stedTekst, ref2Str, ref2Navn = hentStedTekst(
		qid, 'P20', { 'utsagn', 'P570' }, ctx, lokalSted, { 'dsted', 'dødssted', 'Død' }, overstyrTid, skjulDato
	)

	-- Fiks for feil 1 og 2: korrekt Dødsfall <dag>-kategori uten "|qv=" inni lenken; følger lokal overstyring når satt
	local leserKatOk = (ctx.leserKategorierAktiv ~= false) and ctx.erArtikkel and not ctx.harEgendefinertQid
	if leserKatOk and kategori.erRegelAktiv('foedslerOgDoedsfall', ctx.kategoriPolicy) and not skjulDato then
		local aar, dagMnd = nil, nil
		if lokalDato then
			local lp = dato.parsLokalDato(lokalDato)
			if lp then
				if not lp.fKr and not lp.upresis then aar = lp.aarTekst end
				dagMnd = lp.dagOgMaaned
			end
		elseif wdDatoVerdi and dato.harAarsPresisjon(wdDatoVerdi) then
			local wdAar = dato.hentAar(wdDatoVerdi)
			if wdAar and not wdAar:find('f%.Kr%.') then aar = wdAar end
			dagMnd = dato.dagOgMaaned(wdDatoVerdi)
		end
		if aar then
			table.insert(ctx.kategorier, kjerne.formaterMal(i18n.kategorier.doedsfallAar, aar))
		end
		if dagMnd then
			table.insert(ctx.kategorier, kjerne.formaterMal(i18n.kategorier.doedsfallDag, dagMnd))
		end
	end

	local utRader = {}
	if datoTekst or stedTekst then
		local alderTekst = ''
		-- En lokal dødsdato gir alder når den er en ren dato med dag, måned og år. Tekst fra
		-- maler som {{dødsdato og alder}} har ofte alderen med fra før, så den lar vi være.
		local doedTid = wdDatoVerdi
		if lokalDato then
			doedTid = nil
			local ren = mw.text.trim((lokalDato:gsub('\127\'"`UNIQ%-%-ref%-[^`]+`"\'\127', '')))
			local lt = not ren:find('[{}<>%[%]%(%)|]') and dato.lokalTilTidVerdi(ren) or nil
			local lp = lt and dato.parsLokalDato(ren)
			local renDato = ren:match('^%d+%.%s*%a+%s+%d+$') or ren:match('^%d%d%d%d%-%d%d%-%d%d$')
			if lt and renDato and lt.precision == 11 and not lp.fKr and not lp.upresis then
				doedTid = lt
			end
		end
		if doedTid then
			local raaFoedt = foersteLokale(args, { 'født', 'fødselsdato' })
			local foedtTid = nil
			if raaFoedt == 'uten' or raaFoedt == '-' then
				foedtTid = nil
			elseif raaFoedt then
				foedtTid = dato.lokalTilTidVerdi(raaFoedt)
			elseif qid and ctx.wikidataAktiv then
				local _, wf = hentBesteTidUtsagn(qid, 'P569', nil, { krevKilde = erKrev })
				foedtTid = wf
			end
			if foedtTid then
				local alder = dato.beregnAlder(foedtTid, doedTid)
				if alder then
					alderTekst = ' ' .. kjerne.formaterMal(i18n.dato.bleAar, tostring(alder))
				end
			end
		end

		local sammensatt
		if datoTekst and stedTekst then
			if ref1Navn[1] and ref2Navn[1] and ref1Navn[1] == ref2Navn[1] then
				sammensatt = datoTekst .. ' i ' .. stedTekst .. alderTekst .. ref1Str
			else
				sammensatt = datoTekst .. ref1Str .. ' i ' .. stedTekst .. ref2Str .. alderTekst
			end
		elseif datoTekst then
			sammensatt = datoTekst .. alderTekst .. ref1Str
		else
			sammensatt = stedTekst .. ref2Str
		end
		table.insert(utRader, { label = 'Død', innhold = sammensatt, id = 'dod' })
	end

	-- Støtt lokal dødsårsak selv ved |død=uten, og Wikidata P509 med uavhengig kildekrav når død ikke er skjult
	if lokalAarsak == 'uten' or lokalAarsak == '-' then
		ctx.sporing.utenSkjuling = true
	else
		local aarsakTekst = lokalAarsak
		if not aarsakTekst and not skjulDato and qid and ctx.wikidataAktiv then
			local grupper = utvalg.utvalg(qid, {
				property = 'P509',
				velg = 'beste',
				kilde = erKrev and 'krev' or 'vis',
				sporing = ctx.sporing,
			})
			local p509 = grupper[1] and grupper[1].utsagn and grupper[1].utsagn[1]
			if p509 then
				local sv = kjerne.lesSnakVerdi(p509.mainsnak)
				if sv.snaktype == 'value' and type(sv.verdi) == 'table' and sv.verdi.id then
					aarsakTekst = kjerne.hentLenke(sv.verdi.id)
					if aarsakTekst and ctx.kanHaRef('dodsaarsak', { 'dødsårsak', 'Dødsårsak' }) then
						aarsakTekst = aarsakTekst .. kilde.lagRefTagger(ctx.frame, p509, {
							qid = qid,
							pid = 'P509',
							maksKilder = 1,
							kontekst = ctx.kildeKontekst,
						})
					end
				end
			end
		end
		if aarsakTekst then
			table.insert(utRader, { label = 'Dødsårsak', innhold = aarsakTekst, id = 'dodsaarsak' })
		end
	end

	return #utRader > 0 and utRader or nil
end

local function kvalLenkeListe(s, pid)
	local ut = {}
	for _, id in ipairs(kjerne.kvalifikatorIder(s, pid)) do
		local l = kjerne.hentLenke(id)
		if l then table.insert(ut, l) end
	end
	return #ut > 0 and table.concat(ut, ', ') or nil
end

-- Dagnummer for en gregoriansk dato, så vi kan se om to perioder henger sammen.
local function dagnummer(y, m, d)
	local a = math.floor((14 - m) / 12)
	local yy, mm = y + 4800 - a, m + 12 * a - 3
	return d + math.floor((153 * mm + 2) / 5) + 365 * yy + math.floor(yy / 4) - math.floor(yy / 100) + math.floor(yy / 400) - 32045
end

local function kvalTid(s, pid)
	local liste = kjerne.kvalifikatorer(s, pid)
	if #liste ~= 1 then return nil end
	local v = kjerne.lesSnakVerdi(liste[1])
	return v.snaktype == 'value' and v.verdi or nil
end

local function dagFor(tid)
	local d = tid and dato.parsTid(tid)
	if not d or d.fKr or d.presisjon < 11 or d.juliansk then return nil end
	return dagnummer(d.aar, d.maaned, d.dag)
end

-- Periode med full dato når Wikidata har det: «1. oktober 2014 – 1. oktober 2024», «fra 4. februar 2025».
local function periodeTekst(fra, til)
	local f = fra and dato.formaterTid(fra)
	local t = til and dato.formaterTid(til)
	if f and t then
		if f == t then return f end
		local skille = (f:find(' ') or t:find(' ')) and ' – ' or '–'
		return f .. skille .. t
	elseif f then
		return (i18n.dato.fra:gsub('%$1', function() return f end))
	elseif t then
		return (i18n.dato.til:gsub('%$1', function() return t end))
	end
end

local function idSett(s, pid)
	local ider = kjerne.kvalifikatorIder(s, pid)
	table.sort(ider)
	return table.concat(ider, ' ')
end

-- To perioder kan slås sammen når den ene starter dagen etter (eller samme dag som) den andre slutter,
-- og ingenting som vises per periode, er forskjellig. Regjering og rolle hindrer sammenslåing.
local function kanSlaasSammen(tidlig, sen)
	for _, pid in ipairs({ 'P5054', 'P2868' }) do
		if #kjerne.kvalifikatorer(tidlig, pid) > 0 or #kjerne.kvalifikatorer(sen, pid) > 0 then return false end
	end
	if idSett(tidlig, 'P768') ~= idSett(sen, 'P768') or idSett(tidlig, 'P4100') ~= idSett(sen, 'P4100') then
		return false
	end
	local slutt, start = dagFor(kvalTid(tidlig, 'P582')), dagFor(kvalTid(sen, 'P580'))
	return slutt and start and start - slutt >= 0 and start - slutt <= 1 or false
end

--- Periodene for ett verv, nyeste først. Sammenhengende perioder slås sammen.
-- Hver periode: { utsagn = første utsagn, siste = siste utsagn, tekst = periodetekst }
local function vervPerioder(utsagn)
	local liste = {}
	for i, s in ipairs(utsagn) do
		table.insert(liste, { s = s, start = dato.sorteringsDato(s), idx = i })
	end
	table.sort(liste, function(a, b)
		if a.start ~= b.start then return a.start < b.start end
		return a.idx < b.idx
	end)
	local perioder = {}
	for _, e in ipairs(liste) do
		local forrige = perioder[#perioder]
		if forrige and forrige.start ~= '' and e.start ~= '' and kanSlaasSammen(forrige.siste, e.s) then
			forrige.siste = e.s
		else
			table.insert(perioder, { utsagn = e.s, siste = e.s, start = e.start })
		end
	end
	local ut = {}
	for i = #perioder, 1, -1 do
		local per = perioder[i]
		local fra = kvalTid(per.utsagn, 'P580')
		local til = kvalTid(per.siste, 'P582')
		per.tekst = (fra or til) and periodeTekst(fra, til) or dato.formaterPeriode(per.utsagn)
		table.insert(ut, per)
	end
	return ut
end

--- Hvis noen har fylt ut verv i artikkelen, bruker vi disse for å unngå å vise samme verv to ganger.
local function byggVerv(rad, ctx)
	local args = ctx.args
	if trimVerdi(args.embete) == 'uten' or trimVerdi(args.embete) == '-'
		or trimVerdi(args.verv) == 'uten' or trimVerdi(args.verv) == '-' then
		ctx.sporing.utenSkjuling = true
		return nil
	end

	-- Samle lokale verv / verv1..vervN
	local lokaleIndekser = {}
	for k, _ in pairs(args) do
		local suf = tostring(k):match('^verv(%d*)$')
		if suf ~= nil then
			table.insert(lokaleIndekser, { suf = suf, num = (suf == '' and 0 or tonumber(suf)) })
		end
	end

	local utRader = {}
	if #lokaleIndekser > 0 then
		table.sort(lokaleIndekser, function(a, b) return a.num < b.num end)
		for _, item in ipairs(lokaleIndekser) do
			local n = item.suf
			local tittel = trimVerdi(args['verv' .. n])
			if tittel and tittel ~= 'uten' and tittel ~= '-' then
				table.insert(utRader, { type = 'verv_hode', innhold = tittel, id = 'verv' .. n })
				local periode = trimVerdi(args['periode' .. n])
				if periode and periode ~= 'uten' and periode ~= '-' then
					table.insert(utRader, { type = 'verv_periode', innhold = periode, id = 'verv_periode' .. n, klasse = 'ib-verv-del' })
				else
					local fra = trimVerdi(args['fra' .. n])
					local til = trimVerdi(args['til' .. n])
					if fra or til then
						local per = (fra and til) and (fra .. '–' .. til) or (fra and ('fra ' .. fra) or ('til ' .. til))
						table.insert(utRader, { type = 'verv_periode', innhold = per, id = 'verv_periode' .. n, klasse = 'ib-verv-del' })
					end
				end
				local ekstraVervFelt = {
					{ param = 'utnevnt', label = 'Utnevnt av', id = 'utnevnt' },
					{ param = 'monark', label = 'Monark', id = 'monark' },
					{ param = 'president', label = 'President', id = 'president' },
					{ param = 'statsminister', label = 'Statsminister', id = 'statsminister' },
					{ param = 'regjering', label = 'Regjering', id = 'regjering' },
					{ param = 'forgjenger', label = 'Forgjenger', id = 'forgjenger' },
					{ param = 'etterfølger', label = 'Etterfølger', id = 'etterfolger' },
				}
				for _, ef in ipairs(ekstraVervFelt) do
					local val = trimVerdi(args[ef.param .. n])
					if val and val ~= 'uten' and val ~= '-' then
						table.insert(utRader, { label = ef.label, innhold = val, id = ef.id .. n, klasse = 'ib-verv-del' })
					end
				end
				local vara = trimVerdi(args['vara' .. n])
				local varanavn = trimVerdi(args['varanavn' .. n])
				if vara == 'uten' or vara == '-' then vara = nil end
				if varanavn == 'uten' or varanavn == '-' then varanavn = nil end
				if varanavn then
					local vLabel = 'Vararepresentant'
					local vInnhold = varanavn
					if vara and vara ~= 'ja' then
						if vara:find('%[%[') then
							vInnhold = vara .. ', ' .. varanavn
						else
							vLabel = (vara:gsub(':%s*$', ''))
						end
					end
					table.insert(utRader, { label = vLabel, innhold = vInnhold, id = 'vara' .. n, klasse = 'ib-verv-del' })
				elseif vara and vara ~= 'ja' then
					table.insert(utRader, { label = 'Vararepresentant', innhold = vara, id = 'vara' .. n, klasse = 'ib-verv-del' })
				end
				local valgkr = trimVerdi(args['valgkrets' .. n] or args['valgdistrikt' .. n])
				if valgkr and valgkr ~= 'uten' and valgkr ~= '-' then
					table.insert(utRader, { label = 'Valgkrets', innhold = valgkr, id = 'valgkrets' .. n, klasse = 'ib-verv-del' })
				end
				local parti = trimVerdi(args['parti' .. n])
				if parti and parti ~= 'uten' and parti ~= '-' then
					table.insert(utRader, { label = 'Parti', innhold = parti, id = 'verv_parti' .. n, klasse = 'ib-verv-del' })
				end
			end
		end
		return #utRader > 0 and utRader or nil
	end

	if not ctx.wikidataAktiv or not ctx.qid then
		return nil
	end

	-- Hent P39-utsagn fra Wikidata
	local grupperUtvalg = utvalg.utvalg(ctx.qid, {
		property = 'P39',
		velg = 'alle',
		kilde = ctx.krevKildeAlle and 'krev' or 'vis',
	})
	local stmts = grupperUtvalg[1] and grupperUtvalg[1].utsagn or {}
	if #stmts == 0 then return nil end

	-- Ett verv kan ha flere perioder (to perioder som statsminister, sju som stortingsrepresentant).
	-- Vi samler dem under én overskrift per verv og organisasjon (P2389).
	local grupper, rekke = {}, {}
	for i, s in ipairs(stmts) do
		local sv = kjerne.lesSnakVerdi(s.mainsnak)
		if sv.snaktype == 'value' and type(sv.verdi) == 'table' and sv.verdi.id then
			local org = kjerne.kvalifikatorIder(s, 'P2389')[1]
			local nokkel = sv.verdi.id .. '|' .. (org or '')
			local g = grupper[nokkel]
			if not g then
				g = { id = sv.verdi.id, org = org, utsagn = {}, pref = false, sist = '', idx = i }
				grupper[nokkel] = g
				table.insert(rekke, g)
			end
			table.insert(g.utsagn, s)
			g.pref = g.pref or s.rank == 'preferred'
			local d = dato.sorteringsDato(s)
			if d > g.sist then g.sist = d end
		end
	end
	-- Foretrukne verv først, deretter det som sist startet. Verv uten dato til slutt.
	table.sort(rekke, function(a, b)
		if a.pref ~= b.pref then return a.pref end
		if (a.sist ~= '') ~= (b.sist ~= '') then return a.sist ~= '' end
		if a.sist ~= b.sist then return a.sist > b.sist end
		return a.idx < b.idx
	end)

	local maksVerv = rad.maksVerv or 8
	local brukteVervUtsagn = {}
	local kanRef = ctx.kanHaRef(rad.id, { 'embete', 'verv', 'Embete', 'Politiske verv' })
	local resterende = {}

	for gi, g in ipairs(rekke) do
		local lenke = kjerne.hentLenke(g.id)
		if lenke then
			local orgLenke = g.org and kjerne.hentLenke(g.org)
			local tittel = orgLenke and (lenke .. ' i ' .. orgLenke) or lenke
			local perioder = vervPerioder(g.utsagn)
			for _, s in ipairs(g.utsagn) do
				table.insert(brukteVervUtsagn, s)
				if ctx.erBLP and not kilde.harGyldigKilde(s) then
					ctx.sporing.blpUtenKilde = true
				end
			end
			if gi > maksVerv then
				local tider = {}
				for _, per in ipairs(perioder) do
					if per.tekst then table.insert(tider, per.tekst) end
				end
				table.insert(resterende, tittel .. (#tider > 0 and (' (' .. table.concat(tider, ', ') .. ')') or ''))
			else
				local hodeIdx = #utRader + 1
				table.insert(utRader, { type = 'verv_hode', innhold = tittel, id = 'verv_wd_' .. gi })
				for pi, per in ipairs(perioder) do
					local s = per.utsagn
					local refStr = ''
					if kanRef then
						refStr = kilde.lagRefTagger(ctx.frame, s, {
							qid = ctx.qid, pid = 'P39', maksKilder = 1, kontekst = ctx.kildeKontekst,
						})
					end
					local suffiks = gi .. (pi > 1 and ('_' .. pi) or '')
					local rolle = kvalLenkeListe(s, 'P2868')
					local perTekst = per.tekst
					if rolle then perTekst = (perTekst and (perTekst .. ' ') or '') .. '(' .. rolle .. ')' end
					if perTekst then
						table.insert(utRader, { type = 'verv_periode', innhold = perTekst .. refStr, id = 'verv_wd_per_' .. suffiks, klasse = 'ib-verv-del' })
					elseif refStr ~= '' then
						utRader[hodeIdx].innhold = utRader[hodeIdx].innhold .. refStr
					end
					local felt = {
						{ 'P5054', 'Regjering', 'regjering' },
						{ 'P1365', 'Forgjenger', 'forg' },
						{ 'P1366', 'Etterfølger', 'etter' },
						{ 'P768', 'Valgkrets', 'valgkr' },
						{ 'P4100', 'Gruppe', 'gruppe' },
					}
					for _, f in ipairs(felt) do
						-- En sammenslått periode viser forgjenger fra første og etterfølger fra siste del.
						local kildeUtsagn = (f[1] == 'P1366' and per.siste) or s
						local verdi = kvalLenkeListe(kildeUtsagn, f[1])
						if verdi then
							table.insert(utRader, { label = f[2], innhold = verdi, id = 'verv_wd_' .. f[3] .. '_' .. suffiks, klasse = 'ib-verv-del' })
						end
					end
				end
			end
		end
	end

	if #resterende > 0 then
		local utvid = (i18n.liste.visMer:gsub('%$1', function() return tostring(#resterende) end))
		local rest = mw.html.create('div')
			:addClass('mw-collapsible mw-collapsed ib-mer')
			:attr('data-expandtext', utvid)
			:attr('data-collapsetext', i18n.liste.visFaerre)
		local ul = rest:tag('ul'):addClass('ib-liste plainlist mw-collapsible-content')
		for _, tekst in ipairs(resterende) do ul:tag('li'):wikitext(tekst) end
		table.insert(utRader, { type = 'full', innhold = tostring(rest), id = 'verv_wd_flere', klasse = 'ib-verv-flere' })
	end

	local leserKatOk = (ctx.leserKategorierAktiv ~= false) and ctx.erArtikkel and not ctx.harEgendefinertQid
	if leserKatOk and rad.kategori and #brukteVervUtsagn > 0 then
		for _, katNavn in ipairs(kategori.losFraUtsagn(brukteVervUtsagn, rad.kategori, ctx.kategoriPolicy)) do
			table.insert(ctx.kategorier, katNavn)
		end
	end

	return #utRader > 0 and utRader or nil
end

-- «Jens Stoltenbergs signatur», «Hans Nielsen Hauges signatur», «Marx' signatur».
local function signaturAlt(navnTekst)
	if not navnTekst or navnTekst == '' then return 'Signatur' end
	local genitiv = navnTekst:find('[sxzSXZ]$') and (navnTekst .. "'") or (navnTekst .. 's')
	return genitiv .. ' signatur'
end

--- Viser signatur (P109), våpen (P94) og Commons-kategori (P373) nederst i boksen.
local function byggSlutt(rad, ctx)
	local args = ctx.args
	local qid = ctx.qid
	local utRader = {}

	local sig = trimVerdi(args.signatur)
	if sig ~= 'uten' and sig ~= '-' then
		if sig then
			if not sig:find('%[%[') then
				local fil = kjerne.rensFilnavn(sig)
				sig = fil and ('[[Fil:' .. fil .. '|150px|class=skin-invert-image|alt='
					.. mw.text.nowiki(signaturAlt(kjerne.hentEtikettRen(qid))) .. ']]') or nil
			end
		elseif qid and ctx.wikidataAktiv then
			local p109 = utvalg.foerste(qid, 'P109', ctx.krevKildeAlle)
			local sv = p109 and kjerne.lesSnakVerdi(p109.mainsnak)
			if sv and sv.snaktype == 'value' and type(sv.verdi) == 'string' then
				local fil = kjerne.rensFilnavn(sv.verdi)
				if fil then
					sig = '[[Fil:' .. fil .. '|150px|class=skin-invert-image|alt='
						.. mw.text.nowiki(signaturAlt(kjerne.hentEtikettRen(qid))) .. ']]'
				end
			end
		end
		if sig then
			table.insert(utRader, { type = 'signatur', innhold = sig, id = 'signatur' })
		end
	end

	local vaapen = foersteLokale(args, { 'våpenskjold', 'våpen' })
	if vaapen ~= 'uten' and vaapen ~= '-' then
		if vaapen then
			if not vaapen:find('%[%[') then
				local fil = kjerne.rensFilnavn(vaapen)
				vaapen = fil and ('[[Fil:' .. fil .. '|100px|alt=Våpenskjold]]') or nil
			end
		elseif qid and ctx.wikidataAktiv then
			local p94 = utvalg.foerste(qid, 'P94', ctx.krevKildeAlle)
			local sv = p94 and kjerne.lesSnakVerdi(p94.mainsnak)
			if sv and sv.snaktype == 'value' and type(sv.verdi) == 'string' then
				local fil = kjerne.rensFilnavn(sv.verdi)
				if fil then
					vaapen = '[[Fil:' .. fil .. '|100px|alt=Våpenskjold]]'
				end
			end
		end
		if vaapen then
			table.insert(utRader, { type = 'vaapen', innhold = vaapen, id = 'vaapen' })
		end
	end

	local comcat = foersteLokale(args, { 'commonscat', 'commons' })
	if comcat ~= 'uten' and comcat ~= '-' then
		if comcat then
			comcat = kjerne.rensFilnavn(comcat, { 'category', 'kategori' })
		elseif qid and ctx.wikidataAktiv then
			local p373 = utvalg.foerste(qid, 'P373', ctx.krevKildeAlle)
			local sv = p373 and kjerne.lesSnakVerdi(p373.mainsnak)
			if sv and sv.snaktype == 'value' and type(sv.verdi) == 'string' then
				comcat = kjerne.rensFilnavn(sv.verdi, { 'category', 'kategori' })
			end
		end
		if comcat then
			table.insert(utRader, {
				type = 'slutt',
				innhold = '[[commons:Category:' .. kjerne.rensTekst(comcat) .. '|Bilder på Wikimedia Commons]]',
				id = 'commonscat',
			})
		end
	end

	return #utRader > 0 and utRader or nil
end

p.byggere = {
	['person.fodt'] = byggFodt,
	['person.dod'] = byggDod,
	['person.verv'] = byggVerv,
	['person.slutt'] = byggSlutt,
}

function p.fodt()
	return {
		id = 'foedt',
		label = 'Født',
		param = { 'født', 'fødselsdato', 'fsted', 'fødested' },
		-- Til /dok og TemplateData: dato og sted er to felt, ikke aliasser for hverandre
		felt = {
			{ navn = 'født', alias = { 'fødselsdato' }, label = 'Født (dato)' },
			{ navn = 'fsted', alias = { 'fødested' }, label = 'Fødested', wikidata = 'P19' },
		},
		property = 'P569',
		kilde = 'vis',
		bygger = 'person.fodt',
	}
end

function p.dod()
	return {
		id = 'dod',
		label = 'Død',
		param = { 'død', 'dødsdato', 'dsted', 'dødssted', 'dødsårsak' },
		felt = {
			{ navn = 'død', alias = { 'dødsdato' }, label = 'Død (dato)' },
			{ navn = 'dsted', alias = { 'dødssted' }, label = 'Dødssted', wikidata = 'P20' },
			{ navn = 'dødsårsak', label = 'Dødsårsak', wikidata = 'P509' },
		},
		property = 'P570',
		kilde = 'vis',
		bygger = 'person.dod',
	}
end

-- En tilleggsopplysning må høre til et verv som faktisk vises.
local vervfelt = {
	fra = true, til = true, forgjenger = true, ['etterfølger'] = true, valgkrets = true,
	valgdistrikt = true, parti = true, periode = true, regjering = true, statsminister = true,
	monark = true, president = true, utnevnt = true, vara = true, varanavn = true,
}

function p.erVervfelt(navn, args)
	local felt, nr = navn:match('^(.-)(%d*)$')
	return felt == 'verv' or (vervfelt[felt] and args['verv' .. nr] ~= nil)
end

function p.vervBlokker()
	return {
		id = 'verv',
		label = 'Politiske verv',
		param = { 'embete', 'verv' },
		felt = {
			{ navn = 'verv', label = 'Verv (flere: verv1, fra1, til1, periode1, forgjenger1 …)' },
			{ navn = 'embete', label = 'Embete (skriv «uten» for å skjule verv fra Wikidata)' },
		},
		property = 'P39',
		kilde = 'vis',
		maksVerv = 8,
		kategori = {
			regel = 'embete',
			kategoriEgenskap = { 'P6365', 'P910' },
			bareFor = { 'Q9045502' },
		},
		bygger = 'person.verv',
	}
end

function p.slutt()
	return {
		id = 'person_slutt',
		label = 'Signatur / Commons',
		param = { 'signatur', 'våpenskjold', 'våpen', 'commonscat', 'commons' },
		felt = {
			{ navn = 'signatur', label = 'Signatur' },
			{ navn = 'våpenskjold', alias = { 'våpen' }, label = 'Våpenskjold', wikidata = 'P94' },
			{ navn = 'commonscat', alias = { 'commons' }, label = 'Commons-kategori', wikidata = 'P373' },
		},
		property = 'P109',
		kilde = 'skjul',
		bygger = 'person.slutt',
	}
end

return p
