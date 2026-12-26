-- Modul:WikidataKjerne/dato
-- Leser og viser datoer med den presisjonen kilden gir. Ved aldersberegning bruker vi dagens dato i UTC.
local sprak = require('Modul:WikidataKjerne/sprak')
local p = {}

local i18n = mw.loadJsonData('Modul:WikidataKjerne/data/i18n.json')
local snak = require('Modul:WikidataKjerne/snak')

local eksistererCache = {}

function p.nullstillCache()
	eksistererCache = {}
end

local function sideEksisterer(tittel)
	if not tittel or tittel == '' or not (mw and mw.title and mw.title.new) then
		return false
	end
	if eksistererCache[tittel] == nil then
		local ok, t = pcall(mw.title.new, tittel)
		if ok and t then
			local okEx, ex = pcall(function() return t.exists end)
			eksistererCache[tittel] = (okEx and ex == true) or false
		else
			eksistererCache[tittel] = false
		end
	end
	return eksistererCache[tittel]
end

local function dagensDato()
	local t = os.date('!*t')
	return { year = t.year, month = t.month, day = t.day }
end

--- Gir antall dager i måneden, eller nil for et ugyldig månedsnummer. Sett juliansk
-- til true for å bruke skuddårsregelen i den julianske kalenderen.
function p.dagerIMaaned(y, m, juliansk)
	local leap = y % 4 == 0 and (juliansk or y % 100 ~= 0 or y % 400 == 0)
	return ({ 31, leap and 29 or 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 })[m]
end

--- Leser en dato fra Wikidata. Presisjonen avgjør hvilke deler av datoen vi kan bruke.
-- Ved årspresisjon (9) kan både måned og dag være 00. Ved dagspresisjon (11)
-- må datoen finnes i den oppgitte kalenderen.
-- @param tidVerdi table { time = '+1863-12-12T00:00:00Z', precision = 11 }
-- @return table|nil Dato, presisjon, kalender og sorteringstall, eller nil ved ugyldig dato.
function p.parsTid(tidVerdi)
	if type(tidVerdi) ~= 'table' or not tidVerdi.time then
		return nil
	end
	local fortegn, yStr, mStr, dStr = tostring(tidVerdi.time):match('^([%+%-]?)(%d+)%-(%d%d)%-(%d%d)')
	if not yStr then
		return nil
	end
	local aar = tonumber(yStr)
	local maaned = tonumber(mStr)
	local dag = tonumber(dStr)
	local presisjon = tonumber(tidVerdi.precision) or 11
	local fKr = (fortegn == '-')
	local juliansk = tostring(tidVerdi.calendarmodel):match('/Q1985786$')
	local dager = p.dagerIMaaned(aar, maaned, juliansk)
	if presisjon >= 10 and not dager then return nil end
	if presisjon >= 11 and (dag < 1 or dag > dager) then return nil end

	local mNum = (presisjon >= 10 and maaned >= 1 and maaned <= 12) and maaned or 0
	local dNum = (presisjon >= 11 and dag >= 1 and dag <= 31) and dag or 0
	local signertAar = (fKr and -1 or 1) * aar
	local sortTall = signertAar * 10000 + mNum * 100 + dNum

	return {
		aar = aar,
		maaned = (maaned >= 1 and maaned <= 12) and maaned or nil,
		dag = (dag >= 1 and dag <= 31) and dag or nil,
		presisjon = presisjon,
		fKr = fKr,
		sortTall = sortTall,
		aarsPresisjon = (presisjon == 9),
		juliansk = juliansk and true or false,
	}
end

local function julianskDagnummer(y, m, d, juliansk)
	local a = math.floor((14 - m) / 12)
	local y2, m2 = y + 4800 - a, m + 12 * a - 3
	if juliansk then
		return d + math.floor((153 * m2 + 2) / 5) + 365 * y2 + math.floor(y2 / 4) - 32083
	end
	return d + math.floor((153 * m2 + 2) / 5) + 365 * y2 + math.floor(y2 / 4) - math.floor(y2 / 100) + math.floor(y2 / 400) - 32045
end
p.julianskDagnummer = julianskDagnummer

--- Gjør om en dato i den julianske kalenderen til gregoriansk (via juliansk dagnummer).
local function julianskTilGregoriansk(y, m, d)
	local jdn = julianskDagnummer(y, m, d, true)
	local b = jdn + 32044
	local c = math.floor((4 * b + 3) / 146097)
	b = b - math.floor(146097 * c / 4)
	local e = math.floor((4 * b + 3) / 1461)
	b = b - math.floor(1461 * e / 4)
	local mm = math.floor((5 * b + 2) / 153)
	return {
		year = 100 * c + e - 4800 + math.floor(mm / 10),
		month = mm + 3 - 12 * math.floor(mm / 10),
		day = b - math.floor((153 * mm + 2) / 5) + 1,
	}
end
p.julianskTilGregoriansk = julianskTilGregoriansk

--- Gjør om en dato i den gregorianske kalenderen til juliansk (via juliansk dagnummer).
local function gregorianskTilJuliansk(y, m, d)
	local jdn = julianskDagnummer(y, m, d, false)
	local c = jdn + 32082
	local e = math.floor((4 * c + 3) / 1461)
	local f = c - math.floor(1461 * e / 4)
	local mm = math.floor((5 * f + 2) / 153)
	return {
		year = e - 4800 + math.floor(mm / 10),
		month = mm + 3 - 12 * math.floor(mm / 10),
		day = f - math.floor((153 * mm + 2) / 5) + 1,
	}
end
p.gregorianskTilJuliansk = gregorianskTilJuliansk

--- Gjør sorteringstallet fra parsTid om til en tekst med fast lengde. Da kommer
-- også datoer før vår tidsregning i riktig rekkefølge ved tekstsortering.
function p.tallTilSorteringsNoekkel(sortTall)
	if type(sortTall) ~= 'number' then return '' end
	-- Offset på +100 millioner holder verdien godt under 32-bits INT_MAX (2,14 mrd) i Lua 5.1 på Windows
	local forskjoever = 100000000 + sortTall
	if forskjoever < 0 then forskjoever = 0 end
	return string.format('%09d', forskjoever)
end

--- Lager en sorteringsnøkkel direkte fra en tidsverdi på Wikidata.
function p.tilSorteringsNoekkel(tidVerdi)
	local d = p.parsTid(tidVerdi)
	if not d then return '' end
	return p.tallTilSorteringsNoekkel(d.sortTall)
end

--- Skriver datoen på språket til wikien, med den presisjonen Wikidata oppgir.
-- @param opt table|nil { lenke = bool|string, modus = 'ingen'|'spesifikk_hvis_finnes'|'spesifikk'|'dag_og_aar' }
function p.formaterTid(tidVerdi, opt)
	local d = p.parsTid(tidVerdi)
	if not d then
		return nil
	end
	local suffix = d.fKr and (' ' .. sprak.profil.fKr) or ''
	local lenkOpt = opt and opt.lenke
	local modus = nil
	if lenkOpt then
		modus = (type(lenkOpt) == 'string' and lenkOpt)
			or opt.modus
			or (i18n.dato and i18n.dato.lenking)
			or 'ingen'
	end

	if d.presisjon >= 11 and d.dag and d.maaned then
		local mNavn = sprak.maaned(d.maaned) or ''
		local dagDel = string.format(sprak.profil.dag, d.dag, mNavn)
		local aarDel = tostring(d.aar) .. suffix
		local fullDato = dagDel .. ' ' .. aarDel
		if modus == 'spesifikk' then
			return '[[' .. fullDato .. ']]'
		elseif modus == 'spesifikk_hvis_finnes' then
			return sideEksisterer(fullDato) and ('[[' .. fullDato .. ']]') or fullDato
		elseif modus == 'dag_og_aar' then
			return '[[' .. dagDel .. ']] [[' .. aarDel .. ']]'
		end
		return fullDato
	elseif d.presisjon == 10 and d.maaned then
		local mNavn = sprak.maaned(d.maaned) or ''
		return string.format('%s %d%s', mNavn, d.aar, suffix)
	elseif d.presisjon == 9 then
		local aarStr = tostring(d.aar) .. suffix
		if modus == 'dag_og_aar' then
			return '[[' .. aarStr .. ']]'
		end
		return aarStr
	elseif d.presisjon == 8 then
		local tiaar = math.floor(d.aar / 10) * 10
		return string.format(sprak.profil.tiaar, tiaar) .. suffix
	elseif d.presisjon == 7 then
		-- Wikibase lagrer århundrer som ceil(år / 100): +1900 og +1850 er begge «19. århundre» (1801–1900),
		-- mens +1800 er 18. århundre (1701–1800). Nærmeste norske navn er derfor «1800-tallet» for 1801–1900.
		local aarh = math.floor((d.aar - 1) / 100) * 100
		if aarh < 0 then aarh = 0 end
		return string.format(sprak.profil.aarhundre, aarh) .. suffix
	elseif d.presisjon == 6 and sprak.profil.aartusen then
		-- Samme konvensjon som for århundrer: +2000 er 2. årtusen (1001–2000).
		return string.format(sprak.profil.aartusen, math.max(1, math.ceil(d.aar / 1000))) .. suffix
	end
	return tostring(d.aar) .. suffix
end

--- Gir datoen som ÅÅÅÅ-MM-DD, ÅÅÅÅ-MM eller ÅÅÅÅ, avhengig av presisjonen.
function p.tilIso(tidVerdi)
	local d = p.parsTid(tidVerdi)
	if not d or d.fKr then
		return nil
	end
	if d.presisjon >= 11 and d.maaned and d.dag then
		return string.format('%04d-%02d-%02d', d.aar, d.maaned, d.dag)
	elseif d.presisjon == 10 and d.maaned then
		return string.format('%04d-%02d', d.aar, d.maaned)
	elseif d.presisjon == 9 then
		return string.format('%04d', d.aar)
	end
	return nil
end

--- Returnerer årstall som tekst eller nil.
function p.hentAar(tidVerdi)
	local d = p.parsTid(tidVerdi)
	if not d then return nil end
	return tostring(d.aar) .. (d.fKr and (' ' .. sprak.profil.fKr) or '')
end

local function heleAarMellom(start, slutt)
	local aar = slutt.year - start.year
	if slutt.month < start.month or (slutt.month == start.month and slutt.day < start.day) then
		aar = aar - 1
	end
	return aar
end

--- Beregner alderen i hele år på dødsdagen eller, hvis dødsdatoen mangler, i dag.
-- Begge datoene må være kjent på dagen. Et årstall alene er ikke nok.
function p.beregnAlder(foedtVerdi, doedVerdi)
	local f = p.parsTid(foedtVerdi)
	if not f or f.fKr or f.presisjon < 11 or not f.maaned or not f.dag then
		return nil
	end
	local start = { year = f.aar, month = f.maaned, day = f.dag }
	local slutt
	if doedVerdi then
		local d = p.parsTid(doedVerdi)
		if not d or d.fKr or d.presisjon < 11 or not d.maaned or not d.dag then
			return nil
		end
		slutt = { year = d.aar, month = d.maaned, day = d.dag }
		-- Født etter juliansk og død etter gregoriansk kalender (eller omvendt) gir ellers feil alder
		-- rundt bursdagen, f.eks. for personer født i Russland før 1918.
		if f.juliansk ~= d.juliansk then
			if f.juliansk then start = julianskTilGregoriansk(start.year, start.month, start.day) end
			if d.juliansk then slutt = julianskTilGregoriansk(slutt.year, slutt.month, slutt.day) end
		end
	else
		slutt = dagensDato()
		if f.juliansk then start = julianskTilGregoriansk(start.year, start.month, start.day) end
	end

	local aar = heleAarMellom(start, slutt)
	return aar >= 0 and aar or nil
end

--- Sjekker om personen er yngre enn maksAar. Hvis vi mangler nøyaktig fødselsdato,
-- sammenligner vi bare årstallene. Datoer før vår tidsregning gir false.
function p.erFoedtInnenfor(foedtVerdi, maksAar)
	local f = p.parsTid(foedtVerdi)
	if not f or f.fKr then return false end
	local slutt = dagensDato()
	if f.presisjon >= 11 and f.maaned and f.dag then
		local alder = heleAarMellom({ year = f.aar, month = f.maaned, day = f.dag }, slutt)
		return alder >= 0 and alder < maksAar
	end
	local diffAar = slutt.year - f.aar
	return diffAar >= 0 and diffAar < maksAar
end

--- Sjekker om det har gått minst maksAar år siden datoen. Selve årsdagen teller med.
function p.erEldreEnn(tidVerdi, maksAar)
	local d = p.parsTid(tidVerdi)
	if not d or d.fKr then return false end
	local iDag = dagensDato()
	if d.presisjon >= 11 and d.maaned and d.dag then
		return heleAarMellom({ year = d.aar, month = d.maaned, day = d.dag }, iDag) >= maksAar
	end
	return (iDag.year - d.aar) >= maksAar
end

--- Gir dag og måned til kategorinavn som «Dødsfall 10. april».
function p.dagOgMaaned(tidVerdi)
	local d = p.parsTid(tidVerdi)
	if not d or d.presisjon < 11 or not d.dag or not d.maaned then
		return nil
	end
	local mNavn = sprak.maaned(d.maaned)
	if not mNavn then return nil end
	return string.format(sprak.profil.dag, d.dag, mNavn)
end

--- Leser en dato fra en malparameter. Henter ut årstall, eventuelt «f.Kr.», og dag og måned når de finnes.
function p.parsLokalDato(tekst)
	if not tekst or tekst == '' then return nil end
	local s = tostring(tekst)
	-- Fjern strip-markers, <ref>-tagger, wikilenker, HTML-tagger og maler for ren lesing
	s = s:gsub('\127\'"`UNIQ%-[^`]+`"\'\127', ' ')
	s = s:gsub('<!%-%-.-%-%->', ' ')
	-- Fjern selvstengende referanser først, så de ikke sluker teksten frem til neste </ref>.
	local ref = '<[rR][eE][fF]%f[%s/>][^>]*'
	s = s:gsub(ref .. '/>', ' '):gsub(ref .. '>.-</[rR][eE][fF]%s*>', ' ')
	s = s:gsub('%b{}', ' ')
	s = s:gsub('<[^>]+>', ' ')
	s = s:gsub('%[%[[^|%]]+|([^%]]+)%]%]', '%1'):gsub('[%[%]]', '')
	local erFKr = s:find('f%.%s*Kr%.?') ~= nil
	-- «1800-tallet», «1850-årene», «18. århundre» er ikke et årstall
	local sl0 = mw.ustring.lower(s)
	local tiaar = sl0:find('%d%s*%-%s*årene') ~= nil
	local upresis = (sl0:find('%d%s*%-%s*tallet') or tiaar or sl0:find('århundre')) ~= nil

	local dagMnd, dagNum, mndNum = nil, nil, nil
	local dStr, mRaw = s:match('(%d%d?)%.%s*(%a+)')
	if dStr and mRaw then
		local ml = mw.ustring.lower(mRaw)
		for idx, mNavn in ipairs(i18n.dato.maaneder or {}) do
			if ml == mw.ustring.lower(mNavn) then
				local dt = tonumber(dStr)
				if dt and dt >= 1 and dt <= 31 then
					dagNum = dt
					mndNum = idx
					dagMnd = dt .. '. ' .. mNavn
				end
				break
			end
		end
	end
	if not mndNum then
		local sl = mw.ustring.lower(s)
		for idx, mNavn in ipairs(i18n.dato.maaneder or {}) do
			if sl:find('%f[%a]' .. mw.ustring.lower(mNavn) .. '%f[%A]') then
				mndNum = idx
				break
			end
		end
	end

	-- Søk etter 3–4-sifret årstall (f.eks. 1863 eller 750)
	local aarNum = nil
	local aarStr = s:match('%f[%d](%d%d%d%d?)%f[%D]')
	-- Korte årstall krever eksplisitt tidsregning for å skille dem fra dag i måneden.
	if erFKr and not aarStr then
		aarStr = s:match('%f[%d](%d%d?)%s*f%.%s*Kr%.?')
	end
	if aarStr then
		aarNum = tonumber(aarStr)
	end
	if not aarNum and not dagMnd then
		return nil
	end
	return {
		aarNum = aarNum,
		aarTekst = aarNum and (tostring(aarNum) .. (erFKr and (' ' .. sprak.profil.fKr) or '')) or nil,
		dagOgMaaned = dagMnd,
		dag = dagNum,
		maaned = mndNum,
		fKr = erFKr,
		upresis = upresis,
		tiaar = tiaar,
	}
end

--- Gjør en dato fra artikkelen om til samme format som Wikidata bruker. Krever årstall.
function p.lokalTilTidVerdi(tekst)
	local lp = p.parsLokalDato(tekst)
	if not lp or not lp.aarNum then
		return nil
	end
	local fortegn = lp.fKr and '-' or '+'
	local m = lp.maaned or 0
	local d = (lp.maaned and lp.dag) or 0
	-- «1850-årene» er et tiår (presisjon 8), «1800-tallet» et århundre (7).
	local pres = (lp.maaned and lp.dag and 11) or (lp.maaned and 10) or (lp.tiaar and 8) or (lp.upresis and 7) or 9
	return {
		time = string.format('%s%04d-%02d-%02dT00:00:00Z', fortegn, lp.aarNum, m, d),
		precision = pres,
	}
end

-- P1480 (usikkerhet ved opplysningen) – verifisert mot Wikidata 17.12.2026
local USIKKERHET = {
	Q5727902 = 'omtrent',   -- circa
	Q18122778 = 'trolig',   -- presumably
	Q56644435 = 'trolig',   -- probably
}

--- Returnerer i18n-nøkkelen ('omtrent'/'trolig') hvis utsagnet har en P1480-kvalifikator vi kjenner.
function p.usikkerhet(utsagn)
	for _, id in ipairs(snak.kvalifikatorIder(utsagn, 'P1480')) do
		if USIKKERHET[id] then return USIKKERHET[id] end
	end
	return nil
end

--- Setter «ca.» / «trolig» foran en formatert dato når utsagnet er kvalifisert med P1480.
function p.medUsikkerhet(tekst, utsagn)
	if not tekst or tekst == '' then return tekst end
	local noekkel = p.usikkerhet(utsagn)
	local mal = noekkel and i18n.dato[noekkel]
	if not mal then return tekst end
	return (mal:gsub('%$1', function() return tekst end))
end

--- Sjekker om året er kjent, slik at vi kan bruke en kategori som «Fødsler i 1863».
function p.harAarsPresisjon(tidVerdi)
	local d = p.parsTid(tidVerdi)
	return d ~= nil and d.presisjon >= 9
end

local kvalTidVerdi = snak.kvalifikatorVerdi

--- Formaterer tidsperiode fra kvalifikatorene P580/P582 eller P585.
function p.formaterPeriode(utsagn)
	local fra = kvalTidVerdi(utsagn, 'P580')
	local til = kvalTidVerdi(utsagn, 'P582')
	local pkt = kvalTidVerdi(utsagn, 'P585')
	local fraAar = fra and p.hentAar(fra)
	local tilAar = til and p.hentAar(til)
	if fraAar and tilAar then
		if fraAar == tilAar then
			return fraAar
		end
		return fraAar .. '–' .. tilAar
	elseif fraAar then
		return (i18n.dato.fra:gsub('%$1', function() return fraAar end))
	elseif tilAar then
		return (i18n.dato.til:gsub('%$1', function() return tilAar end))
	elseif pkt then
		return p.hentAar(pkt)
	end
	return nil
end

--- Lager en sorteringsnøkkel fra tidspunktet (P585) eller startdatoen (P580).
function p.sorteringsDato(utsagn)
	local v = kvalTidVerdi(utsagn, 'P585') or kvalTidVerdi(utsagn, 'P580')
	if not v then return '' end
	return p.tilSorteringsNoekkel(v)
end

return p
