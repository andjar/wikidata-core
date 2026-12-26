-- Modul:Etterfølgerboks
-- Lager etterfølgerbokser for politiske og andre verv (P39) med forgjenger (P1365)
-- og etterfølger (P1366). Slår sammen sammenhengende perioder i samme embete.
local kjerne = require('Modul:WikidataKjerne')
local def = require('Modul:WikidataKjerne/definisjon')
local dato = require('Modul:WikidataKjerne/dato')
local kilde = require('Modul:WikidataKjerne/kilde')
local snak = require('Modul:WikidataKjerne/snak')

local p = {}

local function splittIder(tekst)
	local sett, finnes = {}, false
	for id in (tekst or ''):gmatch('Q[1-9]%d*') do
		sett[id] = true
		finnes = true
	end
	return sett, finnes
end

local function splittTekstSett(tekst)
	local sett = {}
	for del in (tekst or ''):gmatch('[^,%s]+') do
		sett[del] = true
	end
	return sett
end

local function lesMerknader(tekst)
	local ut = { utsagn = {}, qidAar = {}, qid = {} }
	if not tekst or tekst == '' then return ut end
	for linje in (tekst .. '\n'):gmatch('(.-)\r?\n') do
		local t = mw.text.trim(linje)
		if t ~= '' then
			local nokkel, merknad = t:match('^([^:]+):%s*(.+)$')
			if nokkel and merknad then
				nokkel = mw.text.trim(nokkel)
				merknad = mw.text.trim(merknad)
				local q, aar = nokkel:match('^(Q[1-9]%d*)%s*%((%d%d%d%d)%)$')
				if q and aar then
					ut.qidAar[q .. '|' .. aar] = merknad
				elseif nokkel:match('^Q[1-9]%d*$') then
					ut.qid[nokkel] = merknad
				else
					ut.utsagn[nokkel] = merknad
				end
			end
		end
	end
	return ut
end

local function harKlasse(qid, maalSett, maksDybde)
	maksDybde = maksDybde or 4
	local nivaa, sett = { qid }, { [qid] = true }
	for _ = 0, maksDybde do
		local neste = {}
		for _, id in ipairs(nivaa) do
			if maalSett[id] then return true end
			local prop = (id == qid) and { 'P31', 'P279' } or { 'P279' }
			for _, pid in ipairs(prop) do
				for _, st in ipairs(kjerne.hentBesteUtsagn(id, pid)) do
					local forelder = snak.id(st.mainsnak)
					if forelder and not sett[forelder] then
						sett[forelder] = true
						table.insert(neste, forelder)
					end
				end
			end
		end
		if #neste == 0 then break end
		nivaa = neste
	end
	return false
end

local function datoInfo(st, pid)
	local list = snak.kvalifikatorer(st, pid)
	if #list == 0 then return nil, false end
	for _, sn in ipairs(list) do
		if sn.snaktype == 'novalue' then return nil, true end
		local v = snak.verdi(sn)
		if type(v) == 'table' and v.time then
			return v, false
		end
	end
	return nil, false
end

local function erSammenhengende(forrige, neste)
	if forrige.embete ~= neste.embete then return false end
	if not forrige.slutt or not neste.start then return false end
	local s = dato.parsTid(forrige.slutt)
	local n = dato.parsTid(neste.start)
	if not s or not n or s.fKr or n.fKr then return false end
	if s.presisjon >= 11 and n.presisjon >= 11 then
		local sj = dato.julianskDagnummer(s.aar, s.maaned, s.dag, s.juliansk)
		local nj = dato.julianskDagnummer(n.aar, n.maaned, n.dag, n.juliansk)
		return nj >= sj and (nj - sj) <= 1
	end
	if s.presisjon >= 9 and n.presisjon >= 9 then
		return n.aar == s.aar or n.aar == s.aar + 1
	end
	return false
end

local function formaterAar(tv)
	if not tv then return nil end
	local d = dato.parsTid(tv)
	if not d then return nil end
	if d.fKr then return d.aar .. ' f.Kr.' end
	return tostring(d.aar)
end

local function formaterPeriode(rad)
	local s = formaterAar(rad.start)
	local e = formaterAar(rad.slutt)
	if s and e then
		if s == e then return s end
		return s .. '–' .. e
	elseif s then
		return s .. '–'
	elseif e then
		return '–' .. e
	end
	return nil
end

local function unikeLenker(ider)
	local ut, sett = {}, {}
	for _, id in ipairs(ider or {}) do
		if not sett[id] then
			sett[id] = true
			table.insert(ut, kjerne.hentLenke(id) or id)
		end
	end
	return ut
end

local function finnMerknad(merknader, st, embeteQid, startTv)
	if st and st.id and merknader.utsagn[st.id] then
		return merknader.utsagn[st.id]
	end
	local d = startTv and dato.parsTid(startTv)
	if d and d.aar and merknader.qidAar[embeteQid .. '|' .. tostring(d.aar)] then
		return merknader.qidAar[embeteQid .. '|' .. tostring(d.aar)]
	end
	if merknader.qid[embeteQid] then
		return merknader.qid[embeteQid]
	end
	return nil
end

local function leggTilUnike(maal, kildeListe)
	local sett = {}
	for _, v in ipairs(maal) do sett[v] = true end
	for _, v in ipairs(kildeListe or {}) do
		if not sett[v] then
			sett[v] = true
			table.insert(maal, v)
		end
	end
end

--- Bygger etterfølgerboks ut fra personens P39-utsagn på Wikidata.
function p.vis(frame)
	local args = def.lesArgumenter(frame)
	local qid = args.qid or kjerne.sideElement()
	if not kjerne.erGyldigId(qid) then return '' end

	local embeteFilter, harEmbeteFilter = splittIder(args.embete)
	local klasseFilter, harKlasseFilter = splittIder(args.klasse)
	local utelat = splittIder(args.utelat)
	local utelatHendelse = splittTekstSett(args.utelat_hendelse)
	local visAlle = (args.alle == 'ja')
	local krevKilde = (args.kun_kildebelagt == 'ja')
	local skjulRef = (args.referanser == 'nei')
	local merknader = lesMerknader(args.merknader)

	local erDod = false
	for _, st in ipairs(kjerne.hentBesteUtsagn(qid, 'P570')) do
		local sv = kjerne.lesSnakVerdi(st.mainsnak)
		if sv.snaktype == 'value' or sv.snaktype == 'somevalue' then
			erDod = true
			break
		end
	end

	local rader = {}
	for _, st in ipairs(kjerne.hentAlleUtsagn(qid, 'P39')) do
		if st.rank ~= 'deprecated' then
			local embete = snak.id(st.mainsnak)
			local skipt = (not embete)
				or utelat[embete]
				or (st.id and utelatHendelse[st.id])
				or (harEmbeteFilter and not embeteFilter[embete])
				or (krevKilde and not kilde.harGyldigKilde(st))
			if not skipt and harKlasseFilter then
				if not harKlasse(embete, klasseFilter) then skipt = true end
			end
			if not skipt then
				local forrige = snak.kvalifikatorIder(st, 'P1365')
				local neste = snak.kvalifikatorIder(st, 'P1366')
				if visAlle or #forrige > 0 or #neste > 0 then
					local startTv = datoInfo(st, 'P580')
					local sluttTv, aapenSlutt = datoInfo(st, 'P582')
					local startSort = startTv and dato.tilSorteringsNoekkel(startTv) or nil
					local sluttSort = sluttTv and dato.tilSorteringsNoekkel(sluttTv) or nil
					local m = finnMerknad(merknader, st, embete, startTv)
					table.insert(rader, {
						embete = embete,
						forrige = forrige,
						neste = neste,
						start = startTv,
						slutt = sluttTv,
						aapenSlutt = aapenSlutt,
						startSort = startSort,
						sluttSort = sluttSort,
						utsagnListe = { st },
						merknader = m and { m } or {},
					})
				end
			end
		end
	end

	if #rader == 0 then return '' end

	table.sort(rader, function(a, b)
		if (a.startSort == nil) ~= (b.startSort == nil) then return a.startSort ~= nil end
		if a.startSort and b.startSort and a.startSort ~= b.startSort then
			return a.startSort < b.startSort
		end
		if (a.sluttSort == nil) ~= (b.sluttSort == nil) then return a.sluttSort ~= nil end
		if a.sluttSort and b.sluttSort and a.sluttSort ~= b.sluttSort then
			return a.sluttSort < b.sluttSort
		end
		return a.embete < b.embete
	end)

	-- Slå sammen sammenhengende perioder i samme embete.
	local sammenslaatt = {}
	for _, rad in ipairs(rader) do
		local forrige = sammenslaatt[#sammenslaatt]
		if forrige and erSammenhengende(forrige, rad) then
			forrige.slutt = rad.slutt
			forrige.sluttSort = rad.sluttSort
			forrige.aapenSlutt = rad.aapenSlutt
			forrige.neste = rad.neste
			for _, st in ipairs(rad.utsagnListe) do
				table.insert(forrige.utsagnListe, st)
			end
			leggTilUnike(forrige.merknader, rad.merknader)
		else
			table.insert(sammenslaatt, rad)
		end
	end

	local tbl = mw.html.create('table'):addClass('wikitable wd-tabell wd-etterfolger')
	local hrow = tbl:tag('tr')
	hrow:tag('th'):wikitext('Forgjenger')
	hrow:tag('th'):wikitext('Embete')
	hrow:tag('th'):wikitext('Etterfølger')

	local refKontekst = kilde.nyKontekst(qid)
	for _, rad in ipairs(sammenslaatt) do
		local tr = tbl:tag('tr')

		local forgjengerLenker = unikeLenker(rad.forrige)
		tr:tag('td'):addClass('wd-etterfolger-forgjenger')
			:wikitext(#forgjengerLenker > 0 and table.concat(forgjengerLenker, '<br>') or '—')

		local midt = "'''" .. (kjerne.hentLenke(rad.embete) or rad.embete) .. "'''"
		local refs = ''
		if not skjulRef then
			local refDeler, skrevet = {}, {}
			for _, st in ipairs(rad.utsagnListe) do
				local tag = kilde.lagRefTagger(frame, st, {
					qid = qid, pid = 'P39', kontekst = refKontekst, maksKilder = 1, skrevet = skrevet,
				})
				if tag and tag ~= '' then table.insert(refDeler, tag) end
			end
			refs = table.concat(refDeler)
		end
		midt = midt .. refs

		local periode = formaterPeriode(rad)
		if periode then
			midt = midt .. '<span class="wd-etterfolger-periode">' .. periode .. '</span>'
		end
		if #rad.merknader > 0 then
			midt = midt .. '<span class="wd-etterfolger-merknad">' .. table.concat(rad.merknader, ' · ') .. '</span>'
		end
		tr:tag('td'):addClass('wd-etterfolger-embete'):wikitext(midt)

		local etterfolgerLenker = unikeLenker(rad.neste)
		local hoyre
		if #etterfolgerLenker > 0 then
			hoyre = table.concat(etterfolgerLenker, '<br>')
		elseif not rad.slutt and not erDod then
			hoyre = "''Sittende''"
		else
			hoyre = '—'
		end
		tr:tag('td'):addClass('wd-etterfolger-etterfolger'):wikitext(hoyre)
	end

	local styles = ''
	if frame and frame.extensionTag then
		styles = frame:extensionTag('templatestyles', '', { src = 'Modul:Tabell/styles.css' })
	end
	return styles .. tostring(tbl)
end

return p
