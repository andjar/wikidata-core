-- Modul:Infoboks/felles/kart
-- Koordinater og kart nederst i en infoboks. Skjemaet slår funksjonen på med
--   kart = {
--     property = 'P625',                    -- koordinater på Wikidata
--     param = { 'koordinater' },            -- «59.9133, 10.7389» eller «59°54′48″N 10°44′20″Ø»
--     lat = { 'lat', 'breddegrad' },        -- eller hver koordinat for seg
--     lon = { 'long', 'lengdegrad' },
--     bilde = { 'kart' },                   -- egen kartfil, eller nei/uten for å skjule kartet
--     tekst = { 'karttekst' },
--     zoom = { 'zoom' },
--     standardZoom = 10,
--   }
-- Uten egen kartfil lager vi et interaktivt kart med Kartographer (<mapframe>).
local kjerne = require('Modul:WikidataKjerne')
local kilde = require('Modul:WikidataKjerne/kilde')
local utvalg = require('Modul:WikidataKjerne/utvalg')
local i18n = mw.loadJsonData('Modul:WikidataKjerne/data/i18n.json')

local p = {}

local STANDARD = {
	property = 'P625',
	param = { 'koordinater' },
	lat = { 'lat', 'breddegrad' },
	lon = { 'long', 'lengdegrad' },
	bilde = { 'kart' },
	tekst = { 'karttekst' },
	zoom = { 'zoom' },
	standardZoom = 10,
}
p.STANDARD = STANDARD

local SKJUL = { nei = true, uten = true, ['-'] = true }
local function somListe(v)
	if v == nil then return {} end
	return type(v) == 'table' and v or { v }
end

--- Alle parameternavn kartet bruker, slik at motoren ikke melder dem som ukjente.
function p.parametre(konf)
	konf = type(konf) == 'table' and konf or {}
	local ut = {}
	for _, felt in ipairs({ 'param', 'lat', 'lon', 'bilde', 'tekst', 'zoom' }) do
		for _, navn in ipairs(somListe(konf[felt] or STANDARD[felt])) do table.insert(ut, navn) end
	end
	return ut
end

local function foersteLokale(args, navn)
	for _, n in ipairs(somListe(navn)) do
		local v = args[n]
		if v and mw.text.trim(v) ~= '' then return mw.text.trim(v) end
	end
end

-- Én koordinat: desimaltall («59.9133», «-10,5») eller grader, minutter og sekunder
-- med himmelretning («59°54′48″N», «10° 44' Ø»). Gir tall og eventuell retning.
local function lesKoordinat(s)
	s = mw.text.trim(s or '')
	if s == '' then return nil end
	-- Himmelretningen står sist. «Ø» er to byte i UTF-8, så vi sjekker den for seg.
	local retning = ''
	local rest = s
	if s:find('Ø%s*$') then
		retning = 'Ø'
		rest = s:gsub('Ø%s*$', '')
	elseif s:find('ø%s*$') then
		retning = 'Ø'
		rest = s:gsub('ø%s*$', '')
	else
		local r = s:match('([NnSsEeWwVv])%s*$')
		if r then
			retning = r:upper()
			rest = s:gsub('[NnSsEeWwVv]%s*$', '')
		end
	end
	rest = mw.text.trim(rest)
	local negativ = false
	if rest:sub(1, 1) == '-' then
		negativ = true
		rest = rest:sub(2)
	elseif rest:sub(1, 1) == '+' then
		rest = rest:sub(2)
	end
	-- Bindestrek inne i teksten (f.eks. «59-10» eller «2024-05-01») er ikke en gyldig koordinat.
	if rest:find('[%-]') then return nil end
	local tall = {}
	for t in rest:gmatch('%d+[%.,]?%d*') do table.insert(tall, tonumber((t:gsub(',', '.')))) end
	if #tall == 0 or #tall > 3 then return nil end
	if (tall[2] and tall[2] >= 60) or (tall[3] and tall[3] >= 60) then return nil end
	local verdi = tall[1] + (tall[2] or 0) / 60 + (tall[3] or 0) / 3600
	if negativ then verdi = -verdi end
	if retning == 'S' or retning == 'W' or retning == 'V' then verdi = -verdi end
	return verdi, retning
end

--- Leser «breddegrad, lengdegrad» fra én parameter. To desimaltall kan skilles med komma
-- og mellomrom, semikolon eller bare mellomrom. Gir nil hvis teksten ikke kan leses entydig.
function p.lesKoordinater(tekst)
	tekst = mw.text.trim(tekst or '')
	if tekst == '' then return nil end
	local a, b = tekst:match('^(.-)%s*;%s*(.-)$')
	if not a then a, b = tekst:match('^([^,]-[NnSs])[,%s]+(.+)$') end
	if not a then a, b = tekst:match('^(%-?%d+%.?%d*)%s*,%s+(%-?%d+%.?%d*)$') end
	if not a then a, b = tekst:match('^(%-?%d+[%.,]?%d*)%s+(%-?%d+[%.,]?%d*)$') end
	if not a then return nil end
	local lat, rLat = lesKoordinat(a)
	local lon, rLon = lesKoordinat(b)
	if not lat or not lon then return nil end
	if rLat == 'E' or rLat == 'W' or rLat == 'Ø' or rLat == 'V' then return nil end
	if rLon == 'N' or rLon == 'S' then return nil end
	return lat, lon
end

local function gyldig(lat, lon)
	return lat and lon and lat >= -90 and lat <= 90 and lon >= -180 and lon <= 180
end

local function grader(verdi, pos, neg)
	local v = math.abs(verdi)
	local g = math.floor(v)
	local m = math.floor((v - g) * 60)
	local s = math.floor(((v - g) * 60 - m) * 60 + 0.5)
	if s == 60 then s, m = 0, m + 1 end
	if m == 60 then m, g = 0, g + 1 end
	return string.format('%d° %d′ %d″ %s', g, m, s, verdi < 0 and neg or pos)
end

--- «59° 54′ 48″ N, 10° 44′ 20″ Ø», med himmelretninger fra i18n.json.
function p.formater(lat, lon)
	local r = i18n.koordinater or {}
	return grader(lat, r.nord or 'N', r.sor or 'S') .. ', ' .. grader(lon, r.ost or 'Ø', r.vest or 'V')
end

-- Kartographer-kart med én markør. Uten utvidelsen faller vi stille tilbake til ingen kart.
local function mapframe(frame, lat, lon, zoom, tittel)
	local geo = {
		type = 'Feature',
		geometry = { type = 'Point', coordinates = { lon, lat } },
		properties = { title = tittel, ['marker-color'] = '#3366cc', ['marker-size'] = 'medium' },
	}
	local ok, tag = pcall(function()
		return frame:extensionTag('mapframe', mw.text.jsonEncode(geo), {
			width = 'full', height = '220', frameless = '1', align = 'center',
			latitude = tostring(lat), longitude = tostring(lon), zoom = tostring(zoom),
		})
	end)
	return ok and tag or nil
end

--- Lager radene for koordinater og kart. Gir en liste med rader til motoren.
function p.rader(konf, ctx)
	konf = type(konf) == 'table' and konf or {}
	local function k(felt) return konf[felt] or STANDARD[felt] end
	local args, ut = ctx.args, {}

	local lokalKoord = foersteLokale(args, k('param'))
	local skjulKoord = lokalKoord and SKJUL[lokalKoord]
	if skjulKoord then ctx.sporing.utenSkjuling = true end

	local lat, lon, utsagn
	if lokalKoord and not skjulKoord then
		lat, lon = p.lesKoordinater(lokalKoord)
	elseif not skjulKoord then
		local lLat, lLon = foersteLokale(args, k('lat')), foersteLokale(args, k('lon'))
		if lLat or lLon then
			lokalKoord = (lLat or '') .. ', ' .. (lLon or '')
			lat, lon = lesKoordinat(lLat), lesKoordinat(lLon)
		end
	end
	if lokalKoord and not skjulKoord and not gyldig(lat, lon) then
		mw.addWarning(kjerne.formaterMal(i18n.advarsler.ugyldigVerdi, mw.text.nowiki(lokalKoord), 'koordinater', ctx.malNavn or ''))
		lat, lon = nil, nil
	end

	if not lokalKoord and ctx.qid and ctx.wikidataAktiv then
		utsagn = utvalg.foerste(ctx.qid, k('property'), ctx.krevKildeAlle)
		local v = utsagn and kjerne.snakVerdi(utsagn.mainsnak)
		-- Bare koordinater på jorden (Q2). Månekratere og lignende får ikke kart.
		if type(v) == 'table' and gyldig(v.latitude, v.longitude)
			and (not v.globe or tostring(v.globe):match('/Q2$')) then
			lat, lon = v.latitude, v.longitude
		else
			utsagn = nil
		end
	end

	if lat and not skjulKoord then
		local ref = ''
		if utsagn and ctx.kanHaRef('koordinater', somListe(k('param'))) then
			ref = kilde.lagRefTagger(ctx.frame, utsagn, {
				qid = ctx.qid, pid = k('property'), maksKilder = 1, kontekst = ctx.kildeKontekst,
			})
		end
		table.insert(ut, { id = 'koordinater', label = 'Koordinater',
			innhold = '<span class="ib-koordinater">' .. p.formater(lat, lon) .. '</span>' .. ref })
	end

	local kartFil = foersteLokale(args, k('bilde'))
	if kartFil and SKJUL[kartFil] then
		ctx.sporing.utenSkjuling = true
		return ut
	end
	local tekst = foersteLokale(args, k('tekst'))
	local innhold
	if kartFil then
		local fil
		if kartFil:find('%[%[') then
			fil = kartFil
		else
			local ren = kjerne.rensFilnavn(kartFil)
			if ren then
				fil = '[[' .. require('Modul:WikidataKjerne/sprak').profil.fil .. ':' .. ren
					.. '|frameless|upright=1.1' .. (tekst and ('|alt=' .. mw.text.nowiki(tekst)) or '') .. ']]'
			end
		end
		innhold = fil
	elseif lat then
		local zoom = tonumber(foersteLokale(args, k('zoom')) or '')
		if not zoom or zoom < 0 or zoom > 18 then zoom = k('standardZoom') end
		local tittel = kjerne.rensTekst(args.navn or (ctx.qid and kjerne.hentEtikettRen(ctx.qid)) or '')
		innhold = mapframe(ctx.frame, lat, lon, math.floor(zoom), tittel)
	end
	if innhold then
		if tekst then
			innhold = innhold .. '<div class="ib-bildetekst">' .. tekst .. '</div>'
		end
		table.insert(ut, { type = 'full', id = 'kart', innhold = innhold })
	end
	return ut
end

return p
