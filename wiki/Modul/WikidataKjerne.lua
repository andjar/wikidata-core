-- Modul:WikidataKjerne
-- Her finner du funksjonene som infobokser, tabeller og tekstmaler bruker.
-- Modulen oppslag henter bare de delene av et Wikidata-element vi trenger.
-- Den tar vare på svarene så vi kan bruke dem flere ganger på samme side.
local dato = require('Modul:WikidataKjerne/dato')
local snak = require('Modul:WikidataKjerne/snak')
local i18n = mw.loadJsonData('Modul:WikidataKjerne/data/i18n.json')

local p = {}
local oppslag = require('Modul:WikidataKjerne/oppslag')
for navn, fn in pairs(oppslag) do p[navn] = fn end

local sprak = require('Modul:WikidataKjerne/sprak')

--- Bytter ut $1, $2 osv. med argumentene i samme rekkefølge. Et $2 i selve teksten blir stående.
function p.formaterMal(mal, ...)
	if not mal then return '' end
	local verdier = { ... }
	return (tostring(mal):gsub('%$(%d+)', function(idx)
		local v = verdier[tonumber(idx)]
		return v ~= nil and tostring(v) or ('$' .. idx)
	end))
end

-- Andre moduler kan bruke disse funksjonene uten å laste inn snak selv.
p.snakVerdi = snak.verdi
p.snakId = snak.id
p.snakBelop = snak.belop
p.snakTall = snak.tall
p.snakEnhet = snak.enhet
p.kvalifikatorer = snak.kvalifikatorer
p.kvalifikator = snak.kvalifikator
p.kvalifikatorVerdi = snak.kvalifikatorVerdi
p.kvalifikatorIder = snak.kvalifikatorIder

--- Leser hovedverdien eller en kvalifikator. Bruk resultatets snaktype når du må skille
-- mellom ukjent verdi (somevalue), ingen verdi (novalue) og et felt som mangler (missing).
-- For en kjent verdi får du også verdi og datatype. Ugyldige data gir snaktype = 'invalid'.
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

--- Hindrer at MediaWiki tolker tekst fra Wikidata som wikitekst. En etikett som
-- «X[[Kategori:Y]]» skal for eksempel vises ordrett uten å legge siden i kategorien.
function p.rensTekst(s)
	if s == nil then return nil end
	return mw.text.nowiki(tostring(s))
end

--- Koder spesialtegn i tekst som skal stå i et HTML-attributt, for eksempel title.
function p.rensAttributt(s)
	if s == nil then return nil end
	return mw.text.encode(tostring(s))
end

--- Prosentkoder mellomrom og tegn som kan bryte en ekstern lenke i wikiteksten.
-- Bruk funksjonen på adressen i [adresse lenketekst], også i fotnoter. Den sjekker
-- verken protokollen eller nettstedet. Mangler adressen, får du nil.
function p.tryggUrl(url)
	if url == nil then return nil end
	return (tostring(url):gsub('[%s%[%]{}|<>"\']', function(c)
		return string.format('%%%02X', string.byte(c))
	end))
end

local CONTENT_LANG = mw.language.getContentLanguage()
local MINUSTEGN = (CONTENT_LANG:formatNum(-1):gsub('1$', ''))
local DESIMALSKILLE = CONTENT_LANG:formatNum(0.5):match('^0(.-)5$') or ','
p.desimalskille = DESIMALSKILLE

local STANDARD_FIL_PREFIKSER = { 'fil', 'file', 'image', 'bilde' }

--- Fjerner kjente fil-/kategoriprefikser (uansett store/små bokstaver) og ulovlige lenketegn.
function p.rensFilnavn(s, prefikser)
	if s == nil then return nil end
	local r = mw.text.trim(tostring(s))
	if r == '' then return nil end
	local lav = mw.ustring.lower(r)
	for _, pre in ipairs(prefikser or STANDARD_FIL_PREFIKSER) do
		local m = lav:match('^' .. pre .. '%s*:%s*')
		if m then
			r = mw.ustring.sub(r, mw.ustring.len(m) + 1)
			break
		end
	end
	r = mw.text.trim((r:gsub('[|%[%]{}\r\n<>]', '')))
	return r ~= '' and r or nil
end

--- Bruker skilletegnene som gjelder for språket på wikien. Send inn en streng for å
-- beholde avsluttende nuller. På bokmål blir «20.30» til «20,30». Angi opt.desimaler
-- hvis tallet skal rundes av til et bestemt antall desimaler.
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
		return CONTENT_LANG:formatNum(tall)
	end
	local ut = CONTENT_LANG:formatNum(tonumber(heltall ~= '' and heltall or '0'))
	if fortegn == '-' then
		-- Språkets eget minustegn (nb: «−»); legges på separat så også -0,5 får fortegn
		ut = MINUSTEGN .. ut
	end
	if desimal ~= '' then
		ut = ut .. DESIMALSKILLE .. desimal
	end
	return ut
end

--- Gir etiketten som wikitekst, eller nil hvis den mangler. Etiketter på andre
-- språk enn dem wikien regner som lokale, får et eget lang-attributt.
function p.hentEtikett(qid)
	local tekst, spraak = p.hentEtikettMedSpraak(qid)
	if not tekst then return nil end
	if spraak and not sprak.lokale[spraak] then
		return '<span lang="' .. mw.text.encode(spraak) .. '">' .. p.rensTekst(tekst) .. '</span>'
	end
	return p.rensTekst(tekst)
end

--- Lenker til artikkelen på denne wikien. Bruk overstyrTekst for å vise for eksempel
-- et historisk navn. Uten en artikkel får du lenketeksten eller etiketten som vanlig tekst.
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

--- Avgjør om malen skal behandle personen som levende. Elementet må gjelde et menneske (Q5).
-- Opplysninger om dødsfall i malen eller på Wikidata går foran fødselsdatoen.
-- Når fødselsdatoen er kjent, er grensen 115 år. Uten dato sjekker vi når personen
-- var aktiv (P1317) og om fødselsdatoen uttrykkelig er oppgitt som ukjent.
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

	-- Bruk fødselsdatoen i artikkelen først hvis vi kan lese den.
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

	-- Et gammelt tidspunkt for virksomhet (P1317) kan utelukke at personen lever.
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

--- Lenker til egenskapen på Wikidata. Alle utsagn om samme egenskap deler denne lenken.
function p.redigeringslenke(qid, pid, tekst)
	if not qid or not pid then return '' end
	return '[[d:' .. qid .. '#' .. pid .. '|' .. (tekst or 'Wikidata') .. ']]'
end

--- Velger den nyeste opplysningen innenfor høyeste aktuelle rang. Datoen hentes fra
-- datoKvalPid (vanligvis P585). Som standard kreves en kilde. For folketall utelates
-- også tall som gjelder en del av området (P518).
-- Resultatet inneholder bl.a. utsagn, formatert, aar og kildeStatus. Send med valg.frame
-- for å få en fotnote i refTag. Hvis ingen utsagn oppfyller kravene, får du nil.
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

--- Henter folketallet (P1082) med måletidspunkt (P585) for valg.qid eller siden du står på.
-- Kommuneinfoboksen og {{Befolkning}} bruker samme funksjon. Se hentSisteMedDato for returverdiene.
function p.hentBefolkning(valg)
	valg = valg or {}
	local qid = valg.qid
	if not qid or qid == '' then
		qid = p.sideElement()
	end
	if not qid then return nil end
	return p.hentSisteMedDato(qid, 'P1082', 'P585', valg)
end

--- Viser hvilke utsagn som ble valgt, uten å sette inn fotnoter. Prøv i forhåndsvisningen
-- med {{#invoke:WikidataKjerne|forklar|felt=befolkning|qid=Q585}}. Bruk egenskap=P1082
-- i stedet for felt=befolkning for å se utvalget uten særreglene for folketall.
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
