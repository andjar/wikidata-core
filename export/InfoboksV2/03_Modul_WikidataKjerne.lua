-- Modul:WikidataKjerne
-- Samlet kjerne for sikker, cache-vennlig og aspektminimal Wikidata-tilgang.
-- Alle oppslag rutes gjennom getBestStatements / getAllStatements / getLabelWithLang /
-- getSitelink / getReferencedEntityId med per-parse memoisering (aldri getEntity).
local dato = require('Modul:WikidataKjerne/dato')
local snak = require('Modul:WikidataKjerne/snak')
local i18n = mw.loadJsonData('Modul:WikidataKjerne/data/i18n.json')

local p = {}

local besteCache = {}
local alleCache = {}
local etikettCache = {}
local lenkeCache = {}
local instansCache = {}
local spraakEtikettCache = {}
local foreldetCache = {}

local NORSKE_SPRAAK = { nb = true, nn = true, no = true, mul = true }

--- Erstatter $1, $2, ... bokstavelig i én passasje (sikker mot %-tegn og $2 i verdier).
function p.formaterMal(mal, ...)
	if not mal then return '' end
	local verdier = { ... }
	return (tostring(mal):gsub('%$(%d+)', function(idx)
		local v = verdier[tonumber(idx)]
		return v ~= nil and tostring(v) or ('$' .. idx)
	end))
end

--- Sjekker om en streng er en gyldig Wikibase entitets-ID (Q... eller P...).
function p.erGyldigId(id)
	if type(id) ~= 'string' or id == '' then return false end
	if mw and mw.wikibase and mw.wikibase.isValidEntityId then
		return mw.wikibase.isValidEntityId(id)
	end
	return id:match('^[QP][1-9]%d*$') ~= nil
end

--- Nullstiller per-parse cacher (nyttig for enhetstester som gjenbruker samme Lua-instans).
function p.nullstillCache()
	besteCache = {}
	alleCache = {}
	etikettCache = {}
	lenkeCache = {}
	instansCache = {}
	spraakEtikettCache = {}
	foreldetCache = {}
end

-- Lesere for snaks og kvalifikatorer (se Modul:WikidataKjerne/snak), eksportert her for moduler utenfor kjernen
p.snakVerdi = snak.verdi
p.snakId = snak.id
p.snakBelop = snak.belop
p.snakTall = snak.tall
p.snakEnhet = snak.enhet
p.kvalifikatorer = snak.kvalifikatorer
p.kvalifikator = snak.kvalifikator
p.kvalifikatorVerdi = snak.kvalifikatorVerdi
p.kvalifikatorIder = snak.kvalifikatorIder

--- Henter beste utsagn (C.Px) med per-parse memoisering.
function p.hentBesteUtsagn(qid, pid)
	if not p.erGyldigId(qid) or not p.erGyldigId(pid) then
		return {}
	end
	local k = qid .. ':' .. pid
	if not besteCache[k] then
		besteCache[k] = mw.wikibase.getBestStatements(qid, pid) or {}
	end
	return besteCache[k]
end

--- Henter alle ikke-utdaterte (ikke-deprecated) utsagn (C.Px) med per-parse memoisering.
-- @param opt table|nil { medForeldet = true } tar også med utsagn med foreldet rang. Bare for oppslag der
--   verdien brukes som teknisk nøkkel (f.eks. landkode til flagg), aldri for opplysninger som vises.
function p.hentAlleUtsagn(qid, pid, opt)
	if not p.erGyldigId(qid) or not p.erGyldigId(pid) then
		return {}
	end
	local k = qid .. ':' .. pid
	if opt and opt.medForeldet then
		if not foreldetCache[k] then
			foreldetCache[k] = mw.wikibase.getAllStatements(qid, pid) or {}
		end
		return foreldetCache[k]
	end
	if not alleCache[k] then
		local alle = mw.wikibase.getAllStatements(qid, pid) or {}
		local filtrert = {}
		for _, s in ipairs(alle) do
			if s.rank ~= 'deprecated' then
				table.insert(filtrert, s)
			end
		end
		alleCache[k] = filtrert
	end
	return alleCache[k]
end

--- Leser en snak trygt med eksplisitt håndtering av value / somevalue / novalue.
function p.lesSnakVerdi(snak)
	if type(snak) ~= 'table' then
		return { snaktype = 'missing', verdi = nil }
	end
	local st = snak.snaktype or 'value'
	if st == 'somevalue' then
		return { snaktype = 'somevalue', verdi = i18n.snaktype.somevalue }
	elseif st == 'novalue' then
		return { snaktype = 'novalue', verdi = nil }
	elseif st == 'value' and snak.datavalue then
		return {
			snaktype = 'value',
			verdi = snak.datavalue.value,
			datatype = snak.datatype or snak.datavalue.type,
		}
	end
	return { snaktype = 'invalid', verdi = nil }
end

--- Henter ren etikett + språkkode via getLabelWithLang (L.xx) med memoisering.
function p.hentEtikettMedSpraak(qid)
	if not p.erGyldigId(qid) then
		return nil, nil
	end
	if not etikettCache[qid] then
		local tekst, spraak = mw.wikibase.getLabelWithLang(qid)
		etikettCache[qid] = { tekst = tekst or false, spraak = spraak or false }
	end
	local c = etikettCache[qid]
	return c.tekst or nil, c.spraak or nil
end

--- Henter ren etiketttekst (uten HTML lang-span; egnet til sitater og sorteringsnøkler).
function p.hentEtikettRen(qid)
	local tekst = p.hentEtikettMedSpraak(qid)
	return tekst
end

--- Henter etikett med <span lang="..."> når språket faller tilbake utenfor nb/nn/no.
--- Gjør ren tekst fra Wikidata (etiketter, enspråklig tekst, strenger) trygg å sette inn som wikitekst.
-- Uten dette kan en etikett som «X[[Kategori:Y]]__NOINDEX__» legge artikkelen i kategorier,
-- skjule den for søkemotorer eller ødelegge lenken den står i.
function p.rensTekst(s)
	if s == nil then return nil end
	return mw.text.nowiki(tostring(s))
end

--- Gjør ren tekst trygg som verdi i et HTML-attributt (title="…", data-sort-value="…").
-- rensTekst er for wikitekst; i attributter må « " < > & » kodes som HTML-entiteter i stedet.
function p.rensAttributt(s)
	if s == nil then return nil end
	return mw.text.encode(tostring(s))
end

--- Etikett på ett bestemt språk (L.xx), uten reservespråk; nil hvis den mangler.
function p.hentEtikettPaaSpraak(qid, spraak)
	if not p.erGyldigId(qid) or not spraak then return nil end
	local k = qid .. ':' .. spraak
	if spraakEtikettCache[k] == nil then
		spraakEtikettCache[k] = mw.wikibase.getLabelByLang(qid, spraak) or false
	end
	return spraakEtikettCache[k] or nil
end

--- Formaterer et tall med innholdsspråkets skilletegn (desimalkomma, tusenskille fra fem siffer).
-- Tar beløpet som streng når det finnes, slik at Wikidatas siffer beholdes («20.30» -> «20,30»,
-- ikke «20,3»). Med opt.desimaler rundes det til fast antall desimaler.
-- @param verdi string|number
-- @param opt table|nil { desimaler = n }
function p.formaterTall(verdi, opt)
	if verdi == nil then return nil end
	local streng = tostring(verdi):gsub('^%+', '')
	local tall = tonumber(streng)
	if not tall then return nil end
	if opt and opt.desimaler then
		streng = string.format('%.' .. tonumber(opt.desimaler) .. 'f', tall)
	elseif type(verdi) == 'number' then
		streng = (string.format('%.10f', tall):gsub('0+$', ''):gsub('%.$', ''))
	end
	local fortegn, heltall, desimal = streng:match('^(%-?)(%d*)%.?(%d*)$')
	if not heltall then
		return mw.language.getContentLanguage():formatNum(tall)
	end
	local lang = mw.language.getContentLanguage()
	local ut = lang:formatNum(tonumber(heltall ~= '' and heltall or '0'))
	if fortegn == '-' then
		-- Språkets eget minustegn (nb: «−»); legges på separat så også -0,5 får fortegn
		ut = (lang:formatNum(-1):gsub('1$', '')) .. ut
	end
	if desimal ~= '' then
		local skille = lang:formatNum(0.5):match('^0(.-)5$') or ','
		ut = ut .. skille .. desimal
	end
	return ut
end

function p.hentEtikett(qid)
	local tekst, spraak = p.hentEtikettMedSpraak(qid)
	if not tekst then return nil end
	if spraak and not NORSKE_SPRAAK[spraak] then
		return '<span lang="' .. mw.text.encode(spraak) .. '">' .. p.rensTekst(tekst) .. '</span>'
	end
	return p.rensTekst(tekst)
end

--- Henter sitelink for nowiki (S) med memoisering.
function p.hentSitelink(qid)
	if not p.erGyldigId(qid) then return nil end
	if lenkeCache[qid] == nil then
		lenkeCache[qid] = mw.wikibase.getSitelink(qid) or false
	end
	return lenkeCache[qid] or nil
end

--- Bygger intern lenke [[Side|Visning]] eller [[Side]] eller etikett.
function p.hentLenke(qid, overstyrTekst)
	if not qid or qid == '' then return nil end
	local side = p.hentSitelink(qid)
	-- overstyrTekst kommer fra Wikidata (historiske navn, P1448), og behandles som ren tekst
	if overstyrTekst and overstyrTekst ~= '' then
		if side then
			if overstyrTekst ~= side then
				return '[[' .. side .. '|' .. p.rensTekst(overstyrTekst) .. ']]'
			end
			return '[[' .. side .. ']]'
		end
		return p.rensTekst(overstyrTekst)
	end
	if side then
		local tekst, spraak = p.hentEtikettMedSpraak(qid)
		local visning
		if tekst and tekst ~= '' and (not spraak or NORSKE_SPRAAK[spraak]) then
			visning = tekst
		else
			visning = (side:gsub('%s+%b()$', ''))
		end
		if visning and visning ~= '' and visning ~= side then
			return '[[' .. side .. '|' .. p.rensTekst(visning) .. ']]'
		end
		return '[[' .. side .. ']]'
	end
	return p.hentEtikett(qid)
end

--- Sjekker P31-klasse med trygg håndtering av 3-veis retur fra getReferencedEntityId:
-- string = treff, nil = ikke treff, false = ressursgrense nådd (fail-open).
function p.sjekkInstansAv(qid, maalKlasser)
	if not p.erGyldigId(qid) then
		return false, false
	end
	local key = qid .. ':' .. table.concat(maalKlasser, ',')
	if instansCache[key] == nil then
		local res = mw.wikibase.getReferencedEntityId(qid, 'P31', maalKlasser)
		if res == false then
			instansCache[key] = { treff = false, uavklart = true }
		elseif type(res) == 'string' then
			instansCache[key] = { treff = res, uavklart = false }
		else
			instansCache[key] = { treff = false, uavklart = false }
		end
	end
	local c = instansCache[key]
	return c.treff, c.uavklart
end

local MAKS_LEVEALDER = 115

local function harAktivLokalVerdi(args, navneliste)
	if type(args) ~= 'table' then return nil end
	for _, n in ipairs(navneliste) do
		local v = args[n]
		if v ~= nil then
			local t = mw.text.trim(tostring(v))
			if t ~= '' and t ~= 'uten' and t ~= '-' then
				return t
			end
		end
	end
	return nil
end

local function harDoedsUtsagn(qid, pid)
	for _, s in ipairs(p.hentBesteUtsagn(qid, pid)) do
		local st = s.mainsnak and s.mainsnak.snaktype or 'value'
		-- Både eksplisitt verdi og «ukjent verdi» (somevalue) på P570/P20/P509 betyr at personen er død
		if st == 'value' or st == 'somevalue' then
			return true
		end
	end
	return false
end

--- Returnerer true dersom elementet er et menneske (P31 = Q5), ikke har dødsangivelse
-- (verdi eller somevalue på P570/P20/P509 eller lokale felt), og er under 115 år (eller mangler fødselsdato uten dødsdato/floruit).
function p.erLevendePerson(qid, lokalArgs)
	if not p.erGyldigId(qid) then return false end
	local p31 = p.hentBesteUtsagn(qid, 'P31')
	local erMenneske = false
	for _, s in ipairs(p31) do
		local v = p.lesSnakVerdi(s.mainsnak)
		if v.snaktype == 'value' and type(v.verdi) == 'table' and v.verdi.id == 'Q5' then
			erMenneske = true
			break
		end
	end
	if not erMenneske then return false end

	if harAktivLokalVerdi(lokalArgs, { 'død', 'dødsdato', 'dsted', 'dødssted', 'dødsårsak' }) then
		return false
	end
	-- |død=uten skjuler bare feltet i boksen; dødsangivelser på Wikidata gjelder fortsatt.
	-- (Er dødsdatoen på Wikidata feil, må den rettes der – ellers får en død person «Levende personer» og alder.)
	if harDoedsUtsagn(qid, 'P570') or harDoedsUtsagn(qid, 'P20') or harDoedsUtsagn(qid, 'P509') then
		return false
	end

	-- Sjekk 115-årsgrense på lokal fødselsdato først (presisjonsbevisst via lokalTilTidVerdi)
	local lokalFoedt = harAktivLokalVerdi(lokalArgs, { 'født', 'fødselsdato' })
	if lokalFoedt then
		local lTid = dato.lokalTilTidVerdi(lokalFoedt)
		if lTid then
			return dato.erFoedtInnenfor(lTid, MAKS_LEVEALDER)
		end
		local pd = dato.parsLokalDato(lokalFoedt)
		if pd and pd.fKr then return false end
	end

	local medKilde, utenKilde = {}, {}
	local harSomevalue = false
	for _, s in ipairs(p.hentBesteUtsagn(qid, 'P569')) do
		local sv = p.lesSnakVerdi(s.mainsnak)
		if sv.snaktype == 'value' and type(sv.verdi) == 'table' and sv.verdi.time then
			if type(s.references) == 'table' and #s.references > 0 then
				table.insert(medKilde, sv.verdi)
			else
				table.insert(utenKilde, sv.verdi)
			end
		elseif sv.snaktype == 'somevalue' then
			harSomevalue = true
		end
	end

	local kandidatTider = (#medKilde > 0) and medKilde or utenKilde
	if #kandidatTider > 0 then
		for _, tv in ipairs(kandidatTider) do
			if dato.erFoedtInnenfor(tv, MAKS_LEVEALDER) then
				return true
			end
		end
		return false
	end

	-- Uten fødselsdato: sjekk floruit (P1317) og somevalue på P569 før BLP-sikring
	for _, s in ipairs(p.hentBesteUtsagn(qid, 'P1317')) do
		local sv = p.lesSnakVerdi(s.mainsnak)
		if sv.snaktype == 'value' and type(sv.verdi) == 'table' and sv.verdi.time then
			if not dato.erFoedtInnenfor(sv.verdi, MAKS_LEVEALDER) then
				return false
			end
		end
	end
	if harSomevalue then
		return false
	end

	return true
end

--- Returnerer direkte redigeringslenke til et utsagn på Wikidata (d:Q...#P...).
function p.redigeringslenke(qid, pid, tekst)
	if not qid or not pid then return '' end
	return '[[d:' .. qid .. '#' .. pid .. '|' .. (tekst or 'Wikidata') .. ']]'
end

--- Henter nyeste verdi med tilhørende datokvalifikator og referanse (f.eks. P1082 + P585).
-- Brukes identisk av Mal:Infoboks norsk kommune og Mal:Befolkning for å garantere
-- samme tall, samme datovalg og samme <ref name="wd-..."> fotnote.
function p.hentSisteMedDato(qid, pid, datoKvalPid, valg)
	valg = valg or {}
	if not p.erGyldigId(qid) or not p.erGyldigId(pid) then
		return nil
	end
	local kildeMod = require('Modul:WikidataKjerne/kilde')
	local stmts = p.hentAlleUtsagn(qid, pid)
	local datoKval = datoKvalPid or 'P585'
	local krevKilde = (valg.krevKilde ~= false)

	-- 1. Ekskluder delmengder (P518) for befolkning når minst ett totalutsagn finnes,
	-- og sorter etter (preferred, datert før udatert, nyeste dato) UTEN å berøre referanser ennå.
	local ekskluderP518 = (pid == 'P1082' and valg.ekskluderDeler ~= false)
	local harHelhet = false
	if ekskluderP518 then
		for _, s in ipairs(stmts) do
			local sv = p.lesSnakVerdi(s.mainsnak)
			if sv.snaktype == 'value' and #snak.kvalifikatorer(s, 'P518') == 0 then
				harHelhet = true
				break
			end
		end
	end

	local kandidater = {}
	for idx, s in ipairs(stmts) do
		local sv = p.lesSnakVerdi(s.mainsnak)
		local erDel = harHelhet and #snak.kvalifikatorer(s, 'P518') > 0
		if sv.snaktype == 'value' and not erDel then
			local tidV = snak.kvalifikatorVerdi(s, datoKval)
			local parsed = tidV and dato.parsTid(tidV) or nil
			table.insert(kandidater, {
				utsagn = s,
				snak = sv,
				tidVerdi = tidV,
				harDato = (parsed ~= nil),
				sortTall = parsed and parsed.sortTall or 0,
				presisjon = parsed and parsed.presisjon or 0,
				pref = (s.rank == 'preferred'),
				idx = idx,
			})
		end
	end

	if #kandidater == 0 then
		return nil
	end

	table.sort(kandidater, function(a, b)
		if a.pref ~= b.pref then return a.pref end
		if a.harDato ~= b.harDato then return a.harDato end
		if a.harDato and a.sortTall ~= b.sortTall then return a.sortTall > b.sortTall end
		return a.idx < b.idx
	end)

	local function raaNoekkel(snak)
		local v = snak and snak.verdi
		if type(v) == 'table' then
			return (tostring(v.amount or v.id or v.time or v.text or ''):gsub('^%+', ''))
		end
		return tostring(v or '')
	end

	-- 2. Evaluer kilder bare i øverste datonivå (og fall kun tilbake til eldre nivå hvis krevKilde krever det)
	local valgt = nil
	local valgtHarKilde = false
	local harKonflikt = false
	local i = 1
	while i <= #kandidater do
		local nivPref = kandidater[i].pref
		local nivHarDato = kandidater[i].harDato
		local nivTall = kandidater[i].sortTall
		local j = i
		while j < #kandidater and kandidater[j + 1].pref == nivPref and kandidater[j + 1].harDato == nivHarDato and kandidater[j + 1].sortTall == nivTall do
			j = j + 1
		end

		local godkjente = {}
		local trengerScore = krevKilde or (j > i) or (valg.medRef ~= false)
		for k = i, j do
			local cand = kandidater[k]
			local sc = trengerScore and kildeMod.besteScore(cand.utsagn) or nil
			cand.harKilde = (sc ~= nil)
			cand.kildeScore = sc or 999999
			if (not krevKilde) or cand.harKilde then
				table.insert(godkjente, cand)
			end
		end

		if #godkjente > 0 then
			table.sort(godkjente, function(a, b)
				if a.harKilde ~= b.harKilde then return a.harKilde end
				if a.kildeScore ~= b.kildeScore then return a.kildeScore < b.kildeScore end
				return a.idx < b.idx
			end)
			valgt = godkjente[1]
			valgtHarKilde = valgt.harKilde
			local vKey = raaNoekkel(valgt.snak)
			for k = 2, #godkjente do
				if raaNoekkel(godkjente[k].snak) ~= vKey then
					harKonflikt = true
					break
				end
			end
			break
		end
		i = j + 1
	end

	if not valgt then
		return nil
	end
	if harKonflikt and valg.sporing then
		valg.sporing.motstridendeWikidata = true
	end
	local belopStr = nil
	local formatert = nil
	if type(valgt.snak.verdi) == 'table' and valgt.snak.verdi.amount then
		belopStr = tostring(valgt.snak.verdi.amount):gsub('^%+', '')
		local belopTall = tonumber(belopStr)
		formatert = belopTall and mw.language.getContentLanguage():formatNum(belopTall) or belopStr
	else
		formatert = tostring(valgt.snak.verdi or '')
	end

	local aar = valgt.tidVerdi and dato.hentAar(valgt.tidVerdi) or nil
	local datoFormatert = valgt.tidVerdi and dato.formaterTid(valgt.tidVerdi) or nil
	local erGammel = false
	if valgt.tidVerdi and valg.maksAlder and valg.maksAlder > 0 then
		erGammel = dato.erEldreEnn(valgt.tidVerdi, valg.maksAlder)
	end

	local refTag = ''
	if valg.frame and valg.medRef ~= false and valgtHarKilde then
		refTag = kildeMod.lagRefTagger(valg.frame, valgt.utsagn, {
			qid = qid,
			pid = pid,
			maksKilder = valg.maksKilder or 1,
			kontekst = valg.kildeKontekst,
		})
	end

	return {
		belop = belopStr,
		formatert = formatert,
		aar = aar,
		datoFormatert = datoFormatert,
		presisjon = valgt.presisjon,
		refTag = refTag,
		erGammel = erGammel,
		kildeStatus = valgtHarKilde and 'ok' or 'ukildebelagt',
		harKonflikt = harKonflikt,
		utsagn = valgt.utsagn,
	}
end

--- Høy-nivå API for befolkningstall (P1082 + P585), delt mellom infobokser og {{Befolkning}}.
function p.hentBefolkning(valg)
	valg = valg or {}
	local qid = valg.qid
	if not qid or qid == '' then
		qid = mw.wikibase.getEntityIdForCurrentPage()
	end
	if not qid then return nil end
	return p.hentSisteMedDato(qid, 'P1082', 'P585', valg)
end

return p
