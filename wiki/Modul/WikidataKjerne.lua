-- Modul:WikidataKjerne
-- Samlet kjerne for sikker, cache-vennlig og aspektminimal Wikidata-tilgang.
-- Alle oppslag rutes gjennom getBestStatements / getAllStatements / getLabelWithLang /
-- getSitelink / getReferencedEntityId med per-parse memoisering (aldri getEntity).
local dato = require('Modul:WikidataKjerne/dato')
local snak = require('Modul:WikidataKjerne/snak')
local i18n = mw.loadJsonData('Modul:WikidataKjerne/data/i18n.json')

local p = {}
local oppslag = require('Modul:WikidataKjerne/oppslag')
for navn, fn in pairs(oppslag) do p[navn] = fn end

local sprak = require('Modul:WikidataKjerne/sprak')

--- Erstatter $1, $2, ... bokstavelig i én passasje (sikker mot %-tegn og $2 i verdier).
function p.formaterMal(mal, ...)
	if not mal then return '' end
	local verdier = { ... }
	return (tostring(mal):gsub('%$(%d+)', function(idx)
		local v = verdier[tonumber(idx)]
		return v ~= nil and tostring(v) or ('$' .. idx)
	end))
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

--- Henter etikett med <span lang="..."> når språket faller tilbake utenfor de lokale språkene.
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

--- Gjør en nettadresse fra Wikidata trygg som mål i en ekstern lenke «[url tekst]».
-- Wikibase godtar adresser med tegn som avslutter lenken eller tolkes som wikitekst. Inne i <ref> blir
-- innholdet utvidet på nytt, så «]», «{{», «|» og «''» kan ellers lekke maler, kategorier eller formatering.
-- Tegnene prosentkodes; adressen peker fortsatt til samme ressurs.
function p.tryggUrl(url)
	if url == nil then return nil end
	return (tostring(url):gsub('[%s%[%]{}|<>"\']', function(c)
		return string.format('%%%02X', string.byte(c))
	end))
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
	if spraak and not sprak.lokale[spraak] then
		return '<span lang="' .. mw.text.encode(spraak) .. '">' .. p.rensTekst(tekst) .. '</span>'
	end
	return p.rensTekst(tekst)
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
		if tekst and tekst ~= '' and (not spraak or sprak.lokale[spraak]) then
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
	local utvalg = require('Modul:WikidataKjerne/utvalg')
	local spec = { property = pid, rang = 'alle', velg = { nyeste = datoKvalPid or 'P585' } }
	if pid == 'P1082' and valg.ekskluderDeler ~= false then
		spec.utenKvalifikator = require('Modul:WikidataKjerne/egenskaper').felt('befolkning').wikidata.utenKvalifikator
	end
	spec.kilde = valg.krevKilde ~= false and 'krev' or 'vis'
	spec.sporing = {}
	local gruppe = utvalg.utvalg(qid, spec)[1]
	if not gruppe then return nil end
	local st = gruppe.utsagn[1]
	local valgt = utvalg.fakta(qid, pid, st, datoKvalPid or 'P585', valg.medRef ~= false or spec.kilde == 'krev')
	local valgtHarKilde = valgt.kildestatus == 'ok'
	local harKonflikt = gruppe.konflikt
	if harKonflikt and valg.sporing then
		valg.sporing.motstridendeWikidata = true
	end
	local belopStr = nil
	local formatert = nil
	if type(valgt.verdi) == 'table' and valgt.verdi.amount then
		belopStr = tostring(valgt.verdi.amount):gsub('^%+', '')
		formatert = p.formaterTall(belopStr) or belopStr
	else
		formatert = tostring(valgt.verdi or '')
	end

	local aar = valgt.tidspunkt and dato.hentAar(valgt.tidspunkt) or nil
	local datoFormatert = valgt.tidspunkt and dato.formaterTid(valgt.tidspunkt) or nil
	local erGammel = false
	if valgt.tidspunkt and valg.maksAlder and valg.maksAlder > 0 then
		erGammel = dato.erEldreEnn(valgt.tidspunkt, valg.maksAlder)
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
		kildeStatus = valgt.kildestatus,
		harKonflikt = harKonflikt,
		utsagn = valgt.utsagn,
	}
end

--- Høy-nivå API for befolkningstall (P1082 + P585), delt mellom infobokser og {{Befolkning}}.
function p.hentBefolkning(valg)
	valg = valg or {}
	local qid = valg.qid
	if not qid or qid == '' then
		qid = p.sideElement()
	end
	if not qid then return nil end
	return p.hentSisteMedDato(qid, 'P1082', 'P585', valg)
end

-- Redaktørverktøy. Bruk samme utvalg som feltet, uten å registrere referanser.
function p.forklar(frame)
	local a = require('Modul:WikidataKjerne/definisjon').lesArgumenter(frame)
	local id = a.qid or p.sideElement()
	local felt = a.felt and require('Modul:WikidataKjerne/egenskaper').felt(a.felt)
	local spec = felt and felt.wikidata or { property = a.egenskap, velg = 'beste' }
	local pid = spec.property
	if not id or not id:match('^Q[1-9]%d*$') or not pid or not pid:match('^P[1-9]%d*$') or (a.felt and not felt) then
		return 'Velg et gyldig element og et kjent felt eller en egenskap.'
	end
	if a.kun_kildebelagt == 'ja' then spec.kilde = 'krev' end
	local utvalg = require('Modul:WikidataKjerne/utvalg')
	local valgt = {}
	for _, gr in ipairs(utvalg.utvalg(id, spec)) do
		for _, st in ipairs(gr.utsagn) do valgt[st.id or st] = true end
	end
	local ut = { p.redigeringslenke(id, pid, id .. ' · ' .. pid) }
	local datoPid = type(spec.velg) == 'table' and spec.velg.nyeste or nil
	for i, st in ipairs(p.hentAlleUtsagn(id, pid, { medForeldet = true })) do
		local f = utvalg.fakta(id, pid, st, datoPid, true)
		local status = 'ikke valgt'
		if valgt[st.id or st] then status = 'valgt'
		elseif st.rank == 'deprecated' then status = 'foreldet rang'
		elseif f.verdi == nil then status = 'mangler konkret verdi'
		elseif spec.utenKvalifikator and p.kvalifikator(st, spec.utenKvalifikator) then
			status = 'utelatt på grunn av ' .. spec.utenKvalifikator
		elseif spec.kilde == 'krev' and f.kildestatus ~= 'ok' then status = 'mangler godkjent kilde' end
		local tid = f.tidspunkt and dato.tilIso(f.tidspunkt)
		table.insert(ut, '* ' .. p.rensTekst(st.id or i) .. ' – ' .. status .. ' (' .. f.kildestatus
			.. (tid and (', ' .. tid) or '') .. ')')
	end
	if #ut == 1 then table.insert(ut, '* Ingen utsagn.') end
	return table.concat(ut, '\n')
end

return p
