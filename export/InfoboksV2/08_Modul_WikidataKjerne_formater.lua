-- Modul:WikidataKjerne/formater
-- Delt register av verdiformatere. Henter etiketter og forkortelser direkte fra Wikidata.
--
-- En formater får én snak (hovedverdi eller kvalifikator) og opsjoner, og returnerer
-- { tekst = wikitekst, noekkel = sammenligningsnøkkel, sortering = nøkkel for sorterbare tabeller (valgfri) }
-- eller nil:
--   F[navn] = function(snak, opt) ... end
-- opt.utsagn er utsagnet snaken hører til; formatere som viser periode, år eller usikkerhet leser
-- kvalifikatorene der. Domenemoduler (f.eks. Modul:Tabell/format/sport) lager egne formatere med
-- samme signatur og sender dem inn som opt.formatere; de går foran registeret her.
--   formater.formaterSnak(snak, 'tall', { desimaler = 2 })      -- én verdi, f.eks. en kvalifikator
--   formater.formaterUtsagn(utsagn, 'lenke', { frame = frame }) -- hovedverdien i et utsagn
local kjerne = require('Modul:WikidataKjerne')
local dato = require('Modul:WikidataKjerne/dato')
local navn = require('Modul:WikidataKjerne/navn')

local i18n = mw.loadJsonData('Modul:WikidataKjerne/data/i18n.json')

local p = {}

local IUCN_KODE = {
	Q237350 = 'EX', Q239509 = 'EW', Q10594853 = 'RE', Q219127 = 'CR',
	Q96377276 = 'EN', Q278113 = 'VU', Q719675 = 'NT', Q211005 = 'LC',
	Q3245245 = 'DD', Q3350324 = 'NE', Q3350305 = 'NA',
}

local function rodlisteIkonFil(kode)
	if kode == 'RE' or kode == 'EW' or kode == 'CR' or kode == 'EN' or kode == 'VU' or kode == 'NT' or kode == 'LC' then
		return 'Status_iucn3.1_reg-' .. kode .. '-no.svg'
	elseif kode == 'DD' then
		return 'Status_none_DD.svg'
	elseif kode == 'EX' then
		return 'Status_iucn3.1_EX-no.svg'
	end
	return nil
end

local function hentIucnKode(qid)
	for _, s in ipairs(kjerne.hentBesteUtsagn(qid, 'P1813')) do
		local sv = kjerne.lesSnakVerdi(s.mainsnak)
		if sv.snaktype == 'value' and type(sv.verdi) == 'table' and sv.verdi.text and #sv.verdi.text == 2 then
			return sv.verdi.text:upper()
		end
	end
	return IUCN_KODE[qid]
end

local function kvalDatoTekst(s)
	local v = kjerne.kvalifikatorVerdi(s, { 'P585', 'P580' })
	return v and dato.hentAar(v) or nil
end

local function kvalLenkeListe(s, pid)
	local ut = {}
	for _, id in ipairs(kjerne.kvalifikatorIder(s, pid)) do
		local l = kjerne.hentLenke(id)
		if l then table.insert(ut, l) end
	end
	return ut
end

local function visNavnForSted(qid, s, opt)
	if opt and opt.navnPaa then
		local krav = opt.krevKilde and require('Modul:WikidataKjerne/kilde').harGyldigKilde or nil
		local refDato = navn.referansedato(opt.navnPaa, s, opt.artikkelQid, kjerne, nil, krav)
		local histNavn, tvetydig = navn.navnPaa(qid, refDato, kjerne, krav)
		if tvetydig and opt.sporing then
			opt.sporing.tvetydigHistoriskStedsnavn = true
		elseif histNavn and opt.sporing then
			opt.sporing.historiskStedsnavn = true
		end
		return histNavn
	end
	return nil
end

local UKJENT = { tekst = i18n.snaktype.somevalue, noekkel = '__somevalue__' }
local function ukjent()
	return { tekst = UKJENT.tekst, noekkel = UKJENT.noekkel }
end

local F = {}

--- Ren tekst-verdi (streng, ekstern ID eller enspråklig tekst) som trygg wikitekst.
local function tekstVerdi(v)
	local raa
	if type(v) == 'table' then
		raa = v.text or v.amount or v.time
		if raa == nil then return nil end
	else
		raa = v
	end
	raa = tostring(raa)
	return { tekst = kjerne.rensTekst(raa), noekkel = raa }
end

F.etikett = function(sn)
	local sv = kjerne.lesSnakVerdi(sn)
	if sv.snaktype == 'somevalue' then return ukjent() end
	if sv.snaktype ~= 'value' then return nil end
	if type(sv.verdi) == 'table' and sv.verdi.id then
		return { tekst = kjerne.hentEtikett(sv.verdi.id), noekkel = sv.verdi.id }
	end
	return tekstVerdi(sv.verdi)
end

F.lenke = function(sn, opt)
	local sv = kjerne.lesSnakVerdi(sn)
	if sv.snaktype == 'somevalue' then return ukjent() end
	if sv.snaktype ~= 'value' then return nil end
	if type(sv.verdi) == 'table' and sv.verdi.id then
		local qid = sv.verdi.id
		local hist = visNavnForSted(qid, opt and opt.utsagn, opt)
		local tekst = kjerne.hentLenke(qid, hist)
		return { tekst = tekst, noekkel = qid }
	end
	return tekstVerdi(sv.verdi)
end

F['lenke med periode'] = function(sn, opt)
	local base = F.lenke(sn, opt)
	if not base or not base.tekst then return nil end
	local s = opt and opt.utsagn
	local per = s and dato.formaterPeriode(s)
	if per then
		base.tekst = base.tekst .. ' (' .. per .. ')'
	end
	if s and opt.kvalifikatorer then
		local ekstra = {}
		for _, qpid in ipairs(opt.kvalifikatorer) do
			if qpid ~= 'P580' and qpid ~= 'P582' and qpid ~= 'P585' then
				for _, l in ipairs(kvalLenkeListe(s, qpid)) do
					table.insert(ekstra, l)
				end
			end
		end
		if #ekstra > 0 then
			base.tekst = base.tekst .. ' (' .. table.concat(ekstra, ', ') .. ')'
		end
	end
	return base
end

F['lenke med år'] = function(sn, opt)
	local base = F.lenke(sn, opt)
	if not base or not base.tekst then return nil end
	local aar = opt and opt.utsagn and kvalDatoTekst(opt.utsagn)
	if aar then
		base.tekst = base.tekst .. ' (' .. aar .. ')'
	end
	return base
end

--- Tall med norske skilletegn. Wikidatas siffer beholdes; opt.desimaler gir fast antall desimaler.
F.tall = function(sn, opt)
	local sv = kjerne.lesSnakVerdi(sn)
	if sv.snaktype ~= 'value' then return nil end
	local raw = kjerne.snakBelop(sn) or tostring(sv.verdi)
	return {
		tekst = kjerne.formaterTall(raw, { desimaler = opt and opt.desimaler }) or kjerne.rensTekst(raw),
		noekkel = raw,
		sortering = tonumber(raw) and raw or nil,
	}
end

F['tall med år'] = function(sn, opt)
	local base = F.tall(sn, opt)
	if not base then return nil end
	local aar = opt and opt.utsagn and kvalDatoTekst(opt.utsagn)
	if aar then
		base.tekst = base.tekst .. ' (' .. aar .. ')'
	end
	return base
end

-- Korte enhetssymboler; andre enheter vises med etiketten fra Wikidata
local ENHETER = {
	Q712226 = 'km²', Q25343 = 'm²', Q35852 = 'ha', Q185078 = 'dekar', Q81292 = 'acre', Q232291 = 'mi²',
	Q11573 = 'm', Q828224 = 'km', Q174728 = 'cm', Q174789 = 'mm',
	Q11570 = 'kg', Q11574 = 's', Q7727 = 'min', Q25235 = 't',
	Q11579 = 'K', Q25267 = '°C', Q180154 = 'km/t', Q182429 = 'm/s',
}

--- Tall med enhet («100 km²», «8,95 m»).
F.mengde = function(sn, opt)
	local base = F.tall(sn, opt)
	if not base then return nil end
	local unitQid = kjerne.snakEnhet(sn)
	if unitQid then
		local enhet = ENHETER[unitQid] or kjerne.hentEtikett(unitQid)
		if enhet and enhet ~= '' then
			base.tekst = base.tekst .. ' ' .. enhet
		end
	end
	return base
end
F.areal = F.mengde

-- Tidsenheter for varighet, i sekunder. Mengder uten enhet regnes som sekunder.
local SEKUNDER_PER = {
	Q11574 = 1,        -- sekund
	Q723733 = 0.001,   -- millisekund
	Q7727 = 60,        -- minutt
	Q25235 = 3600,     -- time
}

--- Varighet som klokketid: «9,58», «3:09,62», «2:01:09,00» (opt.desimaler, standard 2).
-- Sekunder, millisekunder, minutter og timer regnes om; andre enheter (f.eks. dager eller meter) gir nil.
F.varighet = function(sn, opt)
	local s = kjerne.snakTall(sn)
	if not s then return nil end
	local enhet = kjerne.snakEnhet(sn)
	local faktor = enhet and SEKUNDER_PER[enhet] or (not enhet and 1) or nil
	if not faktor then return nil end
	s = s * faktor
	local desimaler = (opt and opt.desimaler) or 2
	local negativ = s < 0
	local noekkel = tostring(s)
	-- Rund hele tiden først, slik at 59,999 s blir 1:00,00.
	s = tonumber(string.format('%.' .. desimaler .. 'f', math.abs(s)))
	local t = math.floor(s / 3600)
	local m = math.floor((s - t * 3600) / 60)
	local rest = s - t * 3600 - m * 60
	local bredde = desimaler > 0 and (desimaler + 3) or 2
	local sek = string.format('%0' .. bredde .. '.' .. desimaler .. 'f', rest)
	local tekst
	if t > 0 then
		tekst = string.format('%d:%02d:%s', t, m, sek)
	elseif m > 0 then
		tekst = string.format('%d:%s', m, sek)
	else
		tekst = string.format('%.' .. desimaler .. 'f', rest)
	end
	tekst = tekst:gsub('%.', kjerne.formaterTall(0.5):match('^0(.-)5$') or ',')
	return { tekst = (negativ and '−' or '') .. tekst, noekkel = noekkel, sortering = noekkel }
end

F['år'] = function(sn)
	local tid = kjerne.snakVerdi(sn)
	if not dato.harAarsPresisjon(tid) then return nil end
	return { tekst = dato.hentAar(tid), sortering = dato.tilSorteringsNoekkel(tid) }
end

F.dato = function(sn, opt)
	local sv = kjerne.lesSnakVerdi(sn)
	if sv.snaktype == 'somevalue' then return ukjent() end
	if sv.snaktype ~= 'value' then return nil end
	local datoLenke = true
	if opt and opt.datoLenke ~= nil then
		datoLenke = opt.datoLenke
	end
	local tekst = dato.formaterTid(sv.verdi, { lenke = datoLenke })
	-- «ca.»/«trolig» (P1480) gjelder hovedverdien i utsagnet, ikke datoer i kvalifikatorene
	local s = opt and opt.utsagn
	if s and s.mainsnak == sn then
		tekst = dato.medUsikkerhet(tekst, s)
	end
	return {
		tekst = tekst,
		noekkel = dato.tilIso(sv.verdi) or tostring(sv.verdi),
		sortering = dato.tilSorteringsNoekkel(sv.verdi),
	}
end

F.monolingual = function(sn)
	local sv = kjerne.lesSnakVerdi(sn)
	if sv.snaktype ~= 'value' or type(sv.verdi) ~= 'table' then return nil end
	if not sv.verdi.text then return nil end
	return {
		tekst = kjerne.rensTekst(sv.verdi.text),
		noekkel = sv.verdi.text,
	}
end

F.tekst = function(sn)
	local sv = kjerne.lesSnakVerdi(sn)
	if sv.snaktype == 'somevalue' then return ukjent() end
	if sv.snaktype ~= 'value' then return nil end
	return tekstVerdi(sv.verdi)
end

F.url = function(sn)
	local sv = kjerne.lesSnakVerdi(sn)
	if sv.snaktype ~= 'value' then return nil end
	local u = tostring(sv.verdi)
	local sikkerUrl = (u:gsub('%s+', '%%20'):gsub('%[', '%%5B'):gsub('%]', '%%5D'))
	local vis = kjerne.rensTekst((u:gsub('^https?://', ''):gsub('/$', '')))
	return {
		tekst = '[' .. sikkerUrl .. ' ' .. vis .. ']',
		noekkel = u,
	}
end

--- Bilde fra Commons (P18 o.l.): [[Fil:Navn.jpg|<størrelse>|<alt>]].
-- opt.storrelse (standard '50px'), opt.alt (ren tekst; standard elementets etikett når opt.element er satt).
F.bilde = function(sn, opt)
	local v = kjerne.snakVerdi(sn)
	if type(v) ~= 'string' or v == '' then return nil end
	-- Filnavn og alt-tekst kan ikke inneholde lenke- eller parameterskilletegn
	local fil = mw.text.trim((v:gsub('[|%[%]{}\r\n<>]', '')))
	if fil == '' then return nil end
	local alt = opt and opt.alt or (opt and opt.element and kjerne.hentEtikettRen(opt.element)) or nil
	alt = alt and mw.text.trim((tostring(alt):gsub('[|%[%]{}\r\n<>]', ''))) or nil
	return {
		tekst = '[[' .. require('Modul:WikidataKjerne/sprak').profil.fil .. ':' .. fil .. '|' .. ((opt and opt.storrelse) or '50px') .. (alt and alt ~= '' and ('|' .. alt) or '') .. ']]',
		noekkel = fil,
	}
end

-- Landlenke direkte fra Wikidata uten lokal adjektiv-tabell
F.adjektiv = F.lenke

F['rødliste'] = function(sn, opt)
	local qid = kjerne.snakId(sn)
	if not qid then return nil end
	local kode = hentIucnKode(qid)
	if not kode then return nil end
	local tekst
	if opt and opt.frame then
		-- Mal:Rødliste/3.1regEX finnes ikke på nowiki; globalt EX bruker 3.1-utgaven
		local malVersjon = (kode == 'EX') and '3.1' or 'no'
		tekst = opt.frame:expandTemplate{ title = 'Rødliste', args = { kode, malVersjon } }
	else
		local navnLbl = kjerne.hentEtikett(qid)
		local filnavn = rodlisteIkonFil(kode)
		local ikon = filnavn and ('[[Fil:' .. filnavn .. '|240px]]<br />') or ''
		local etikett = navnLbl and ("''" .. navnLbl .. "''") or kode
		tekst = ikon .. kode .. ' — ' .. etikett
	end
	local aar = opt and opt.utsagn and kvalDatoTekst(opt.utsagn)
	if aar then
		tekst = tekst .. ' (' .. aar .. ')'
	end
	return { tekst = tekst, noekkel = kode .. (aar or '') }
end

--- Finner formateren `navn`: først i opt.formatere (domenemodul), så i registeret. nil hvis ukjent.
function p.finn(formatNavn, formatere)
	if formatNavn == nil then return F.lenke end
	return (formatere and formatere[formatNavn]) or F[formatNavn]
end

--- Formaterer én snak (hovedverdi eller kvalifikator).
-- @param sn table snak
-- @param formatNavn string|nil (standard 'lenke'; ukjent navn faller tilbake til 'lenke')
-- @param opt table|nil { utsagn, frame, desimaler, formatere, datoLenke, navnPaa, … }
-- @return { tekst, noekkel } | nil
function p.formaterSnak(sn, formatNavn, opt)
	local fn = p.finn(formatNavn, opt and opt.formatere) or F.lenke
	local res = fn(sn, opt or {})
	if type(res) == 'string' then res = { tekst = res } end
	if not res or not res.tekst or res.tekst == '' then
		return nil
	end
	return res
end

--- Formaterer hovedverdien i ett utsagn med navngitt formater (standard: 'lenke').
function p.formaterUtsagn(s, formatNavn, opt)
	local o = {}
	for k, v in pairs(opt or {}) do o[k] = v end
	o.utsagn = s
	local res = p.formaterSnak(s.mainsnak, formatNavn, o)
	if not res then
		return nil
	end
	res.utsagn = s
	res.dato = dato.sorteringsDato(s)
	res.foretrukket = (s.rank == 'preferred')
	return res
end

function p.hentRegistry()
	return F
end

return p
