-- Modul:WikidataKjerne/kilde
-- Velger kilder fra Wikidata og lager fotnoter med bibliografiske opplysninger.
-- Vi utelater blant annet henvisninger tilbake til Wikipedia.
local kjerne = require('Modul:WikidataKjerne')
local dato = require('Modul:WikidataKjerne/dato')

local scoreKonf = mw.loadJsonData('Modul:WikidataKjerne/data/kildescore.json')
local i18n = mw.loadJsonData('Modul:WikidataKjerne/data/i18n.json')

local sprak = require('Modul:WikidataKjerne/sprak')
local p = {}

local EKSKLUDER_EGENSKAPER = {}
for _, pid in ipairs(scoreKonf.ekskluderEgenskaper or {}) do
	EKSKLUDER_EGENSKAPER[pid] = true
end

local EKSKLUDER_ENHETER = {}
for _, qid in ipairs(scoreKonf.ekskluderEnheter or {}) do
	EKSKLUDER_ENHETER[qid] = true
end

local BIBLIOTEK_KLASSER = {}
for _, qid in ipairs(scoreKonf.bibliotekKlasser or {}) do
	BIBLIOTEK_KLASSER[qid] = true
end

local SPRAAK_KODER = {
	Q9043 = 'no', Q25167 = 'nb', Q25164 = 'nn', Q1860 = 'en',
	Q9027 = 'sv', Q9035 = 'da', Q188 = 'de', Q150 = 'fr',
	Q1321 = 'es', Q652 = 'it', Q7411 = 'nl', Q7737 = 'ru', Q397 = 'la',
}

local verkCache = {}
local egenskapCache = {}

--- Tømmer lagrede oppslag slik at hver test starter med samme utgangspunkt.
function p.nullstillCache()
	verkCache = {}
	egenskapCache = {}
end

local function rensWikitext(s)
	if s == nil then return nil end
	local t = mw.text.trim(tostring(s))
	if t == '' then return nil end
	t = t:gsub('[\r\n]+', ' ')
	-- Full escaping (også '' og __), ikke bare klammer: titler fra Wikidata er ren tekst
	return mw.text.nowiki(t)
end

local function lesFoersteStreng(snaks, pid)
	local liste = snaks and snaks[pid]
	if not liste then return nil end
	for _, sn in ipairs(liste) do
		local v = kjerne.lesSnakVerdi(sn)
		if v.snaktype == 'value' then
			if type(v.verdi) == 'table' and v.verdi.text then
				return tostring(v.verdi.text), v.verdi.language
			elseif type(v.verdi) == 'string' then
				return v.verdi, nil
			end
		end
	end
	return nil
end

local function lesFoersteId(snaks, pid)
	local liste = snaks and snaks[pid]
	if not liste then return nil end
	for _, sn in ipairs(liste) do
		local v = kjerne.lesSnakVerdi(sn)
		if v.snaktype == 'value' and type(v.verdi) == 'table' and v.verdi.id then
			return v.verdi.id
		end
	end
	return nil
end

local function lesFoersteTid(snaks, pid)
	local liste = snaks and snaks[pid]
	if not liste then return nil end
	for _, sn in ipairs(liste) do
		local v = kjerne.lesSnakVerdi(sn)
		if v.snaktype == 'value' and type(v.verdi) == 'table' and v.verdi.time then
			return v.verdi
		end
	end
	return nil
end

local function lesForfattereFraSnaks(snaks)
	local liste = {}
	if snaks.P2093 then
		for _, sn in ipairs(snaks.P2093) do
			local v = kjerne.lesSnakVerdi(sn)
			if v.snaktype == 'value' and type(v.verdi) == 'string' then
				local r = rensWikitext(v.verdi)
				if r then table.insert(liste, r) end
			end
		end
	end
	if #liste == 0 and snaks.P50 then
		for _, sn in ipairs(snaks.P50) do
			local v = kjerne.lesSnakVerdi(sn)
			if v.snaktype == 'value' and type(v.verdi) == 'table' and v.verdi.id then
				local r = rensWikitext(kjerne.hentEtikettRen(v.verdi.id))
				if r then table.insert(liste, r) end
			end
		end
	end
	return liste
end

local function tryggUri(url)
	if type(url) ~= 'string' or url == '' then return nil end
	local ok, uri = pcall(mw.uri.new, url)
	if ok and type(uri) == 'table' then
		return uri
	end
	return nil
end

local function erWikimediaUrl(url)
	if not url then return false end
	local uri = tryggUri(url)
	local host = uri and uri.host and uri.host:lower() or ''
	local rawLow = host == '' and tostring(url):lower() or nil
	for _, dom in ipairs(scoreKonf.ekskluderDomener or {}) do
		if host ~= '' then
			if host == dom or host:sub(-(#dom + 1)) == ('.' .. dom) then
				return true
			end
		elseif rawLow and rawLow:find(dom, 1, true) then
			return true
		end
	end
	return false
end

local function domeneScore(url)
	local uri = tryggUri(url)
	local host = uri and uri.host and uri.host:lower() or ''
	if host == '' then return scoreKonf.standardScore end
	host = host:gsub('^www%.', '')
	if scoreKonf.domeneScore[host] then
		return scoreKonf.domeneScore[host]
	end
	local tld = host:match('%.([^%.]+)$')
	if tld and scoreKonf.domeneScore[tld] then
		return scoreKonf.domeneScore[tld]
	end
	return scoreKonf.standardScore
end

local function normaliserUrl(url)
	local u = mw.text.trim(tostring(url or ''))
	u = u:gsub('^http://', 'https://')
	u = u:gsub('#.*$', '')
	u = u:gsub('/$', '')
	return u
end

local function urlEncodeId(idStr)
	-- Beholder '/' og ':' for f.eks. DOI eller Britannica-stier; bruker eksplisitt ASCII (ikke lokalsensitiv %w)
	local encoded = tostring(idStr):gsub('[^A-Za-z0-9%-%._~/:]', function(c)
		return string.format('%%%02X', string.byte(c))
	end)
	return encoded
end

local function hentFoersteStrengFraEntitet(eid, pid)
	for _, s in ipairs(kjerne.hentBesteUtsagn(eid, pid)) do
		local sv = kjerne.lesSnakVerdi(s.mainsnak)
		if sv.snaktype == 'value' and type(sv.verdi) == 'string' and sv.verdi ~= '' then
			return sv.verdi
		end
	end
	return nil
end

local function hentFoersteIdFraEntitet(eid, pid)
	for _, s in ipairs(kjerne.hentBesteUtsagn(eid, pid)) do
		local sv = kjerne.lesSnakVerdi(s.mainsnak)
		if sv.snaktype == 'value' and type(sv.verdi) == 'table' and sv.verdi.id then
			return sv.verdi.id
		end
	end
	return nil
end

--- Henter tittel, utgiver og språk én gang per verk (P248).
local function hentVerkGrunndata(verkQid)
	if not verkQid or verkQid == '' or EKSKLUDER_ENHETER[verkQid] then
		return nil
	end
	if verkCache[verkQid] ~= nil then
		return verkCache[verkQid] or nil
	end

	local tittel = rensWikitext(kjerne.hentEtikettRen(verkQid))
	if not tittel then
		verkCache[verkQid] = false
		return nil
	end

	local pubQid = hentFoersteIdFraEntitet(verkQid, 'P123')
	local utgiver = pubQid and rensWikitext(kjerne.hentEtikettRen(pubQid)) or nil
	local spraakQid = hentFoersteIdFraEntitet(verkQid, 'P407')
	local spraakKode = spraakQid and SPRAAK_KODER[spraakQid] or nil

	local meta = {
		tittel = tittel,
		utgiver = utgiver,
		spraakKode = spraakKode,
	}
	verkCache[verkQid] = meta
	return meta
end

--- Henter utgivelsesdato, forfatter, ISBN og nettsted først når vi trenger en bokhenvisning.
local function hentVerkMetadata(verkQid)
	local meta = hentVerkGrunndata(verkQid)
	if not meta then return nil end
	if meta._harBokDetaljer then return meta end

	local p577 = kjerne.hentBesteUtsagn(verkQid, 'P577')[1]
	local dSv = p577 and kjerne.lesSnakVerdi(p577.mainsnak)
	if dSv and dSv.snaktype == 'value' then
		meta.datoVis = dato.formaterTid(dSv.verdi)
		meta.datoIso = dato.tilIso(dSv.verdi)
	end

	local forfattere = {}
	for _, s in ipairs(kjerne.hentBesteUtsagn(verkQid, 'P2093')) do
		local sv = kjerne.lesSnakVerdi(s.mainsnak)
		if sv.snaktype == 'value' and type(sv.verdi) == 'string' then
			local r = rensWikitext(sv.verdi)
			if r then table.insert(forfattere, r) end
		end
	end
	if #forfattere == 0 then
		for _, s in ipairs(kjerne.hentBesteUtsagn(verkQid, 'P50')) do
			local sv = kjerne.lesSnakVerdi(s.mainsnak)
			if sv.snaktype == 'value' and type(sv.verdi) == 'table' and sv.verdi.id then
				local r = rensWikitext(kjerne.hentEtikettRen(sv.verdi.id))
				if r then table.insert(forfattere, r) end
			end
		end
	end

	meta.forfattere = forfattere
	meta.isbn = rensWikitext(hentFoersteStrengFraEntitet(verkQid, 'P212'))
	meta._harBokDetaljer = true
	return meta
end

local function hentDirekteUrlMal(pid)
	local prefDir, normDir, prefAny, normAny = nil, nil, nil, nil
	for _, s in ipairs(kjerne.hentAlleUtsagn(pid, 'P1630')) do
		local sv = kjerne.lesSnakVerdi(s.mainsnak)
		if sv.snaktype == 'value' and type(sv.verdi) == 'string' and sv.verdi:find('%$1') then
			local erToolforge = sv.verdi:find('toolforge%.org', 1, true) ~= nil
			if s.rank == 'preferred' then
				if not erToolforge and not prefDir then prefDir = sv.verdi end
				if not prefAny then prefAny = sv.verdi end
			else
				if not erToolforge and not normDir then normDir = sv.verdi end
				if not normAny then normAny = sv.verdi end
			end
		end
	end
	return prefDir or normDir or prefAny or normAny or hentFoersteStrengFraEntitet(pid, 'P3303')
end

--- Ser først etter et lenkemønster i kildescore.json. Hvis det mangler, slår vi
-- opp egenskapen på Wikidata (P1630, P9073, P1629 og P31).
local function hentEgenskapMetadata(pid)
	if not pid or pid == '' then return nil end
	if egenskapCache[pid] ~= nil then
		return egenskapCache[pid] or nil
	end

	local hurtig = scoreKonf.vanligeAutoriteter and scoreKonf.vanligeAutoriteter[pid]
	if hurtig and hurtig.urlMal then
		local meta = {
			pid = pid,
			urlMal = hurtig.urlMal,
			verkQid = hurtig.verkQid,
			score = hurtig.score or scoreKonf.standardScore or 25,
		}
		egenskapCache[pid] = meta
		return meta
	end

	if not kjerne.erGyldigId(pid) then
		egenskapCache[pid] = false
		return nil
	end

	local urlMal = hentDirekteUrlMal(pid)
	if not urlMal or not urlMal:find('%$1') then
		egenskapCache[pid] = false
		return nil
	end

	local verkQid = hentFoersteIdFraEntitet(pid, 'P9073') or hentFoersteIdFraEntitet(pid, 'P1629')

	local erBibliotek = false
	if verkQid and scoreKonf.enhetScore[verkQid] and scoreKonf.enhetScore[verkQid] >= (scoreKonf.bibliotekKatalogScore or 35) then
		erBibliotek = true
	else
		for _, s in ipairs(kjerne.hentBesteUtsagn(pid, 'P31')) do
			local sv = kjerne.lesSnakVerdi(s.mainsnak)
			if sv.snaktype == 'value' and type(sv.verdi) == 'table' and BIBLIOTEK_KLASSER[sv.verdi.id] then
				erBibliotek = true
				break
			end
		end
	end

	local score = domeneScore(kjerne.formaterMal(urlMal, 'test'))
	if verkQid and scoreKonf.enhetScore[verkQid] then
		score = math.min(score, scoreKonf.enhetScore[verkQid])
	end
	if erBibliotek then
		score = math.max(score, scoreKonf.bibliotekKatalogScore or 35)
	end

	local meta = {
		pid = pid,
		urlMal = urlMal,
		verkQid = verkQid,
		score = score,
	}
	egenskapCache[pid] = meta
	return meta
end

local function finnBesteAutoritet(snaks, ref)
	-- Deterministisk rekkefølge via snaks-order, ellers sortert numerisk etter PID (unngår pairs-tilfeldighet)
	local pidOrdre = {}
	local settPid = {}
	if ref and type(ref['snaks-order']) == 'table' then
		for _, pid in ipairs(ref['snaks-order']) do
			if snaks[pid] and not settPid[pid] then
				settPid[pid] = true
				table.insert(pidOrdre, pid)
			end
		end
	end
	local ekstra = {}
	for pid, _ in pairs(snaks) do
		if not settPid[pid] then
			table.insert(ekstra, tostring(pid))
		end
	end
	table.sort(ekstra, function(a, b)
		local na = tonumber(a:match('^P(%d+)$')) or 999999999
		local nb = tonumber(b:match('^P(%d+)$')) or 999999999
		if na ~= nb then return na < nb end
		return a < b
	end)
	for _, pid in ipairs(ekstra) do
		table.insert(pidOrdre, pid)
	end

	local bestePid, besteAut, besteId = nil, nil, nil
	for _, pid in ipairs(pidOrdre) do
		local liste = snaks[pid]
		if not EKSKLUDER_EGENSKAPER[pid] and type(liste) == 'table' and liste[1] and liste[1].datatype == 'external-id' then
			local idVal = lesFoersteStreng(snaks, pid)
			if idVal and idVal ~= '' then
				local aut = hentEgenskapMetadata(pid)
				if aut then
					if not besteAut or aut.score < besteAut.score then
						bestePid, besteAut, besteId = pid, aut, idVal
					end
				end
			end
		end
	end
	return bestePid, besteAut, besteId
end

local function erEkskludertReferanse(ref)
	local snaks = ref and ref.snaks
	if type(snaks) ~= 'table' then return true end

	local url = lesFoersteStreng(snaks, 'P854')
	if url and erWikimediaUrl(url) then
		return true
	end

	-- Må ha minst én substansiell egenskap utenom P143/P4656/P887/P3452/P214 osv.
	local harSubstans = false
	for pid, _ in pairs(snaks) do
		if not EKSKLUDER_EGENSKAPER[pid] then
			harSubstans = true
			break
		end
	end
	if not harSubstans then return true end

	-- Sjekk om P248 er en ekskludert meta-aggregator (f.eks. VIAF) uten annen gyldig kilde
	local verkQid = lesFoersteId(snaks, 'P248')
	if verkQid and EKSKLUDER_ENHETER[verkQid] and not url then
		local _, aut = finnBesteAutoritet(snaks, ref)
		if not aut then
			return true
		end
	end

	return false
end

--- Gir kilden poeng etter reglene i kildescore.json. Lavest poengsum gir høyest
-- prioritet. En kilde vi har utelukket eller ikke kan lage en fotnote av, gir nil.
function p.beregnScore(ref)
	if erEkskludertReferanse(ref) then
		return nil
	end
	local snaks = ref.snaks
	local url = lesFoersteStreng(snaks, 'P854')
	local verkQid = lesFoersteId(snaks, 'P248')
	local _, aut = finnBesteAutoritet(snaks, ref)

	-- Uten tittel kan ikke et frittstående P248-verk bli en fotnote.
	if not url and not aut and not (verkQid and not EKSKLUDER_ENHETER[verkQid]
		and rensWikitext(kjerne.hentEtikettRen(verkQid))) then
		return nil
	end

	local score = scoreKonf.standardScore or 25
	local tittel, tittelSpraak = lesFoersteStreng(snaks, 'P1476')
	if not tittel then tittel = lesFoersteStreng(snaks, 'P1810') end
	local spraakQid = lesFoersteId(snaks, 'P407')
	local spraak = tittelSpraak or (spraakQid and SPRAAK_KODER[spraakQid]) or (aut and aut.spraak)

	if url then
		score = math.min(score, domeneScore(url))
	end
	if verkQid and scoreKonf.enhetScore[verkQid] then
		score = math.min(score, scoreKonf.enhetScore[verkQid])
	end
	if aut and aut.score then
		score = math.min(score, aut.score)
	end
	if spraak and scoreKonf.spraakScore[spraak] then
		score = math.floor((score + scoreKonf.spraakScore[spraak]) / 2)
	end

	if tittel then
		score = score + (scoreKonf.tittelBonus or -3)
	end
	if lesFoersteTid(snaks, 'P577') or lesFoersteTid(snaks, 'P813') then
		score = score + (scoreKonf.datoBonus or -1)
	end

	-- Naken URL uten tittel og uten P248 legges bakerst som nødfallback
	if url and not tittel and not verkQid and not aut then
		score = math.max(score, scoreKonf.nakenUrlScore or 45)
	end

	return score
end

--- Gir den laveste poengsummen blant kildene vi kan bruke, eller nil hvis ingen kan brukes.
function p.besteScore(utsagn)
	local beste = nil
	for _, ref in ipairs((utsagn and utsagn.references) or {}) do
		local sc = p.beregnScore(ref)
		if sc ~= nil and (beste == nil or sc < beste) then
			beste = sc
		end
	end
	return beste
end

--- Sjekker om minst én kilde oppfyller kravene i beregnScore. Om kilden faktisk
-- dokumenterer opplysningen, må en bidragsyter vurdere.
function p.harGyldigKilde(utsagn)
	return p.besteScore(utsagn) ~= nil
end

--- Velger inntil maksKilder kilder, med den laveste poengsummen først.
function p.velgKilder(utsagn, maksKilder)
	local maks = maksKilder or scoreKonf.maksKilder or 1
	if maks <= 0 then return {} end

	local kandidater = {}
	for idx, ref in ipairs((utsagn and utsagn.references) or {}) do
		local sc = p.beregnScore(ref)
		if sc ~= nil then
			table.insert(kandidater, { ref = ref, score = sc, idx = idx })
		end
	end
	table.sort(kandidater, function(a, b)
		if a.score ~= b.score then return a.score < b.score end
		return a.idx < b.idx
	end)

	local ut = {}
	for i = 1, math.min(maks, #kandidater) do
		table.insert(ut, kandidater[i].ref)
	end
	return ut
end

local function byggCoins(felt)
	local deler = { 'ctx_ver=Z39.88-2004' }
	if felt.type == 'bok' then
		table.insert(deler, 'rft_val_fmt=' .. mw.uri.encode('info:ofi/fmt:kev:mtx:book', 'QUERY'))
		table.insert(deler, 'rft.genre=book')
		if felt.tittel then table.insert(deler, 'rft.btitle=' .. mw.uri.encode(mw.text.decode(felt.tittel), 'QUERY')) end
	else
		table.insert(deler, 'rft_val_fmt=' .. mw.uri.encode('info:ofi/fmt:kev:mtx:journal', 'QUERY'))
		table.insert(deler, 'rft.genre=unknown')
		if felt.tittel then table.insert(deler, 'rft.atitle=' .. mw.uri.encode(mw.text.decode(felt.tittel), 'QUERY')) end
		if felt.verk then table.insert(deler, 'rft.jtitle=' .. mw.uri.encode(mw.text.decode(felt.verk), 'QUERY')) end
	end
	if felt.datoIso then table.insert(deler, 'rft.date=' .. mw.uri.encode(felt.datoIso, 'QUERY')) end
	if felt.utgiver then table.insert(deler, 'rft.pub=' .. mw.uri.encode(mw.text.decode(felt.utgiver), 'QUERY')) end
	if felt.url then table.insert(deler, 'rft_id=' .. mw.uri.encode(felt.url, 'QUERY')) end
	return '<span class="Z3988" title="' .. mw.text.encode(table.concat(deler, '&')) .. '"></span>'
end

local function spraakNavnNb(kode)
	if mw.language and mw.language.fetchLanguageName then
		return mw.language.fetchLanguageName(kode, sprak.kode)
	end
	return kode
end

local function leggTilDel(deler, tekst)
	if not tekst then return end
	local ren = mw.text.trim(tostring(tekst)):gsub('%.+$', '')
	if ren ~= '' then
		table.insert(deler, ren)
	end
end

local function formaterCs1(felt, opt)
	local deler = {}
	local harForfatter = (felt.forfattere and #felt.forfattere > 0)
	if harForfatter then
		local forf = table.concat(felt.forfattere, ', '):gsub('%.+$', '')
		if felt.datoVis then
			forf = forf .. ' (' .. felt.datoVis .. ')'
		end
		leggTilDel(deler, forf)
	end

	local tittelStr = felt.tittel or felt.verk
	if felt.url and tittelStr then
		local renUrl = kjerne.tryggUrl(felt.url)
		leggTilDel(deler, '[' .. renUrl .. ' «' .. tittelStr .. '»]')
	elseif tittelStr then
		leggTilDel(deler, "''" .. tittelStr .. "''")
	end

	if felt.verk and felt.tittel and felt.verk ~= felt.tittel then
		leggTilDel(deler, "''" .. felt.verk .. "''")
	end
	if felt.utgiver and felt.utgiver ~= felt.verk then
		leggTilDel(deler, felt.utgiver)
	end
	if not harForfatter and felt.datoVis then
		leggTilDel(deler, felt.datoVis)
	end
	if felt.bind then
		leggTilDel(deler, kjerne.formaterMal(i18n.kilde.bind, felt.bind))
	end
	if felt.side then
		leggTilDel(deler, kjerne.formaterMal(i18n.kilde.side, felt.side))
	end
	if felt.avsnitt then
		leggTilDel(deler, kjerne.formaterMal(i18n.kilde.avsnitt, felt.avsnitt))
	end
	if felt.isbn then
		leggTilDel(deler, 'ISBN ' .. felt.isbn)
	end
	if felt.spraakKode and not sprak.lokale[felt.spraakKode] then
		local sn = spraakNavnNb(felt.spraakKode)
		leggTilDel(deler, kjerne.formaterMal(i18n.kilde.paaSpraak, sn))
	end
	if felt.arkivUrl then
		local renArkUrl = kjerne.tryggUrl(felt.arkivUrl)
		local arkTekst = felt.arkivDatoVis
			and kjerne.formaterMal(i18n.kilde.arkivert, felt.arkivDatoVis)
			or i18n.kilde.arkivertUtenDato
		leggTilDel(deler, '[' .. renArkUrl .. ' ' .. arkTekst .. ']')
	end
	if felt.besoktVis and (felt.url or felt.arkivUrl) then
		leggTilDel(deler, kjerne.formaterMal(i18n.kilde.besokt, felt.besoktVis))
	end

	local hoved = table.concat(deler, '. ') .. '.'
	local cls = (felt.type == 'bok') and 'citation cs1 book' or 'citation cs1 web'
	local htmlStr = '<cite class="' .. cls .. '">' .. hoved .. '</cite>' .. byggCoins(felt)

	if opt and opt.qid and opt.pid then
		htmlStr = htmlStr .. '<span class="wd-referanse-kilde wb-edithandle"> &#91;'
			.. '[[d:' .. opt.qid .. '#' .. opt.pid .. '|' .. i18n.kilde.wikidataLenke .. ']]&#93;</span>'
	end
	return htmlStr
end

--- Lager innholdet i én fotnote. Prøver først nettadressen, deretter en ekstern ID
-- og til slutt et verk (P248). Gir nil hvis ingen av dem kan brukes.
function p.byggSitat(ref, opt)
	if erEkskludertReferanse(ref) then return nil end
	local snaks = ref.snaks
	opt = opt or {}

	local url = lesFoersteStreng(snaks, 'P854')
	local verkQid = lesFoersteId(snaks, 'P248')
	if verkQid and EKSKLUDER_ENHETER[verkQid] then verkQid = nil end

	local side = rensWikitext(lesFoersteStreng(snaks, 'P304'))
	local bind = rensWikitext(lesFoersteStreng(snaks, 'P478'))
	local avsnitt = rensWikitext(lesFoersteStreng(snaks, 'P958'))
	local datoTid = lesFoersteTid(snaks, 'P577')
	local besoktTid = lesFoersteTid(snaks, 'P813')
	local arkivUrl = lesFoersteStreng(snaks, 'P1065')
	local arkivTid = lesFoersteTid(snaks, 'P2960')
	local spraakQid = lesFoersteId(snaks, 'P407')

	local tittelRaw, tittelSpraak = lesFoersteStreng(snaks, 'P1476')
	if not tittelRaw then tittelRaw = lesFoersteStreng(snaks, 'P1810') end
	local tittel = rensWikitext(tittelRaw)
	local spraakKode = tittelSpraak or (spraakQid and SPRAAK_KODER[spraakQid]) or nil
	local forfattere = lesForfattereFraSnaks(snaks)

	local verkMeta = verkQid and hentVerkGrunndata(verkQid) or nil
	local verkNavn = verkMeta and verkMeta.tittel or nil
	local utgiver = verkMeta and verkMeta.utgiver or nil
	if not utgiver then
		local pubQid = lesFoersteId(snaks, 'P123')
		if pubQid then utgiver = rensWikitext(kjerne.hentEtikettRen(pubQid)) end
	end
	spraakKode = spraakKode or (verkMeta and verkMeta.spraakKode) or nil

	local datoVis = datoTid and dato.formaterTid(datoTid) or nil
	local datoIso = datoTid and dato.tilIso(datoTid) or nil
	local besoktVis = besoktTid and dato.formaterTid(besoktTid) or nil
	local arkivDatoVis = arkivTid and dato.formaterTid(arkivTid) or nil

	-- Bruk nettadressen fra kilden (P854).
	if url and not erWikimediaUrl(url) then
		local erNaaken = false
		if not tittel then
			if verkNavn then
				tittel = verkNavn
				verkNavn = nil
			else
				local uri = tryggUri(url)
				local host = uri and uri.host and uri.host:gsub('^www%.', '') or url
				tittel = rensWikitext(host)
				erNaaken = true
			end
		end
		local kanonKey = 'url:' .. normaliserUrl(url)
			.. '|ark:' .. (arkivUrl and normaliserUrl(arkivUrl) or '')
			.. '|s:' .. (side or '') .. '|bd:' .. (bind or '') .. '|av:' .. (avsnitt or '')
		local sitat = formaterCs1({
			type = 'web',
			forfattere = forfattere,
			tittel = tittel,
			verk = verkNavn,
			utgiver = utgiver,
			url = url,
			datoVis = datoVis,
			datoIso = datoIso,
			besoktVis = besoktVis,
			arkivUrl = arkivUrl,
			arkivDatoVis = arkivDatoVis,
			side = side,
			bind = bind,
			avsnitt = avsnitt,
			spraakKode = spraakKode,
		}, opt)
		return {
			sitat = sitat,
			kanoniskNoekkel = kanonKey,
			erNaakenUrl = erNaaken,
		}
	end

	-- Lag en lenke fra den eksterne ID-en og lenkemønsteret.
	local _, aut, autId = finnBesteAutoritet(snaks, ref)
	if aut and autId then
		local effVerkMeta = (not verkMeta and aut.verkQid) and hentVerkGrunndata(aut.verkQid) or verkMeta
		local autVerkNavn = (effVerkMeta and effVerkMeta.tittel) or nil
		if not autVerkNavn then
			local lbl = kjerne.hentEtikettRen(aut.pid)
			if lbl then
				lbl = lbl:gsub('%s*%-?[Ii][Dd]$', ''):gsub('%s+[Ii][Dd]%-nummer$', '')
				autVerkNavn = rensWikitext(lbl)
			end
			autVerkNavn = autVerkNavn or aut.pid
		end
		local syntUrl = kjerne.formaterMal(aut.urlMal, urlEncodeId(autId))
		local autTittel = tittel or (opt.subjektEtikett and rensWikitext(opt.subjektEtikett)) or autVerkNavn
		local kanonKey = 'url:' .. normaliserUrl(syntUrl)
			.. '|s:' .. (side or '') .. '|bd:' .. (bind or '') .. '|av:' .. (avsnitt or '')
		local sitat = formaterCs1({
			type = 'web',
			forfattere = forfattere,
			tittel = autTittel,
			verk = autVerkNavn,
			utgiver = utgiver or (effVerkMeta and effVerkMeta.utgiver) or nil,
			url = syntUrl,
			datoVis = datoVis,
			datoIso = datoIso,
			besoktVis = besoktVis,
			side = side,
			bind = bind,
			avsnitt = avsnitt,
			spraakKode = spraakKode or (effVerkMeta and effVerkMeta.spraakKode) or nil,
		}, opt)
		return {
			sitat = sitat,
			kanoniskNoekkel = kanonKey,
			erNaakenUrl = false,
		}
	end

	-- Vis verket (P248) med sidetall og bind hvis de finnes.
	local bokMeta = verkQid and hentVerkMetadata(verkQid) or nil
	if verkQid and bokMeta then
		if #forfattere == 0 and bokMeta.forfattere then
			forfattere = bokMeta.forfattere
		end
		local kanonKey = 'verk:' .. verkQid .. '|s:' .. (side or '') .. '|bd:' .. (bind or '') .. '|av:' .. (avsnitt or '')
		local sitat = formaterCs1({
			type = 'bok',
			forfattere = forfattere,
			tittel = bokMeta.tittel,
			utgiver = utgiver,
			datoVis = datoVis or bokMeta.datoVis,
			datoIso = datoIso or bokMeta.datoIso,
			besoktVis = besoktVis,
			side = side,
			bind = bind,
			avsnitt = avsnitt,
			isbn = bokMeta.isbn,
			spraakKode = spraakKode,
		}, opt)
		return {
			sitat = sitat,
			kanoniskNoekkel = kanonKey,
			erNaakenUrl = false,
		}
	end

	-- Vi har for få opplysninger til å lage en henvisning.
	return nil
end

--- Oppretter en tabell som holder rede på hvilke kilder vi allerede har vist.
-- Del tabellen mellom radene for å gjenbruke fotnoter i samme infoboks eller tabell.
function p.nyKontekst(qid, sporing, subjektEtikett)
	return {
		qid = qid,
		sporing = sporing or {},
		subjektEtikett = subjektEtikett,
		kanonisk = {},
	}
end

--- Gir teksten som skal settes inn i artikkelen og en liste med fotnotenavn.
-- Oppgi opt.qid og opt.pid for det opprinnelige utsagnet. Bruk samme opt.kontekst
-- for hele tabellen og samme opt.skrevet innenfor én celle for å unngå doble henvisninger.
function p.lagRefTagger(frame, utsagn, opt)
	opt = opt or {}
	if not frame or not utsagn then return '', {} end

	local kontekst = opt.kontekst or p.nyKontekst(opt.qid, nil, opt.subjektEtikett)
	local subjekt = opt.qid or kontekst.qid
	local etikett = opt.subjektEtikett or (subjekt == kontekst.qid and kontekst.subjektEtikett)
		or (subjekt and kjerne.hentEtikettRen(subjekt))

	local valgte = p.velgKilder(utsagn, opt.maksKilder or scoreKonf.maksKilder or 1)
	local tagger, navnListe = {}, {}

	for _, ref in ipairs(valgte) do
		local res = p.byggSitat(ref, {
			qid = opt.qid or kontekst.qid,
			pid = opt.pid,
			subjektEtikett = etikett,
		})
		if res then
			if res.erNaakenUrl and kontekst.sporing then
				kontekst.sporing.naakenUrl = true
			end
			local eksisterende = kontekst.kanonisk[res.kanoniskNoekkel]
			if eksisterende then
				if not opt.skrevet or not opt.skrevet[eksisterende.navn] then
					table.insert(tagger, frame:extensionTag('ref', '', { name = eksisterende.navn }))
					table.insert(navnListe, eksisterende.navn)
				end
			else
				-- Hash selve sitatet så separate #invoke-kall på samme side aldri sender ulik tekst under likt navn
				local hash = mw.hash.hashValue('md5', res.sitat):sub(1, 12)
				local navn = 'wd-' .. hash
				kontekst.kanonisk[res.kanoniskNoekkel] = { navn = navn, sitat = res.sitat }
				table.insert(tagger, frame:extensionTag('ref', res.sitat, { name = navn }))
				table.insert(navnListe, navn)
			end
		end
	end

	if opt.skrevet then
		for _, navn in ipairs(navnListe) do opt.skrevet[navn] = true end
	end
	return table.concat(tagger), navnListe
end

return p
