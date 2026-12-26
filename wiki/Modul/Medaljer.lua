-- Felles medaljegrunnlag for øvelser, delegasjoner og medaljestatistikk.
local k = require('Modul:WikidataKjerne')
local kilde = require('Modul:WikidataKjerne/kilde')
local utvalg = require('Modul:WikidataKjerne/utvalg')
local def = require('Modul:WikidataKjerne/definisjon')
local dato = require('Modul:WikidataKjerne/dato')
local fmt = require('Modul:WikidataKjerne/formater')
local sport = require('Modul:Tabell/format/sport')
local p = {}
local medalje = { Q406039 = 1, Q847956 = 2, Q873364 = 3, Q15243387 = 1, Q15889641 = 2, Q15889643 = 3 }
local navn = { 'Gull', 'Sølv', 'Bronse' }
local function lenke(id)
	return k.hentLenke(id) or '[[d:' .. id .. '|' .. id .. ']]'
end
local function plass(st, brukRang)
	for _, id in ipairs(k.kvalifikatorIder(st, 'P793')) do
		if sport.MERKER[id] and sport.MERKER[id].unntak then return nil end
	end
	local nr
	for _, sn in ipairs(k.kvalifikatorer(st, 'P1352')) do
		local n = k.snakTall(sn)
		if n and nr and n ~= nr then
			mw.addWarning('Ulike plasseringer på samme utsagn. Kontroller P1352.')
			return nil
		end
		nr = n or nr
	end
	local pris
	for _, id in ipairs(k.kvalifikatorIder(st, 'P166')) do
		if medalje[id] then
			if pris and pris ~= medalje[id] then
				mw.addWarning('Ulike medaljer på samme utsagn. Kontroller P166.')
				return nil
			end
			pris = medalje[id]
		end
	end
	if pris and nr and nr ~= pris then
		mw.addWarning('Medalje og plassering stemmer ikke overens.')
		return nil
	end
	return pris or (brukRang and navn[nr] and nr or nil)
end

local function ider(id, pid)
	local ut, sett = {}, {}
	for _, st in ipairs(k.hentBesteUtsagn(id, pid)) do
		local q = k.snakId(st.mainsnak)
		if q and not sett[q] then
			sett[q] = true
			table.insert(ut, q)
		end
	end
	return ut
end

local function valgt(id, klasser)
	if not next(klasser) then return true end
	for _, klasse in ipairs(ider(id, 'P2094')) do
		if klasser[klasse] then return true end
	end
end

-- Slå sammen like utsagn innenfor én øvelse. Behold opprinnelig
-- egenskap for kildehenvisninger også når en utøver er med på et lag.
local function deltakereFor(id, pid, ctx)
	local rader, sett = {}, {}
	for _, st in ipairs(k.hentAlleUtsagn(id, pid)) do
		local deltaker = k.snakId(st.mainsnak)
		local nr = plass(st, ctx.rang)
		if nr and deltaker and (not ctx.krev or kilde.harGyldigKilde(st)) then
			local land = k.kvalifikatorIder(st, 'P1268')
			local lag = pid == 'P1923'
			local delegasjon = lag and deltaker or (#land == 1 and land[1] or nil)
			local rad = sett[deltaker]
			if not rad then
				rad = { id = id, nr = nr, deltaker = deltaker, lag = lag,
					delegasjon = delegasjon, st = st, bidrag = {}, medlemmer = {}, sett = {} }
				sett[deltaker] = rad
				table.insert(rader, rad)
			elseif rad.nr ~= nr or rad.delegasjon ~= delegasjon then
				rad.konflikt = true
				mw.addWarning('Ulike medaljeopplysninger for ' .. deltaker .. ' i ' .. id)
			end
			table.insert(rad.bidrag, { st = st, pid = pid })
			if lag then
				for _, medlem in ipairs(k.kvalifikatorIder(st, 'P527')) do
					if not rad.sett[medlem] then
						rad.sett[medlem] = true
						table.insert(rad.medlemmer, medlem)
					end
				end
			end
		end
	end
	return rader
end

local function hent(ctx)
	local ut, mangler = {}, 0
	local function leggTil(r)
		if r.konflikt then return end
		if not r.delegasjon then mangler = mangler + 1 end
		if not ctx.delegasjon or r.delegasjon == ctx.delegasjon then table.insert(ut, r) end
	end
	for _, id in ipairs(ider(ctx.utgave, 'P527')) do
		if valgt(id, ctx.klasser) then
			local lagFor = {}
			for _, lag in ipairs(deltakereFor(id, 'P1923', ctx)) do
				leggTil(lag)
				if not lag.konflikt then
					for _, medlem in ipairs(lag.medlemmer) do
						if lagFor[medlem] == nil then lagFor[medlem] = lag
						else lagFor[medlem] = false end
					end
				end
			end
			for _, r in ipairs(deltakereFor(id, 'P710', ctx)) do
				local lag = lagFor[r.deltaker]
				if lag == nil then
					leggTil(r)
				elseif lag and not r.konflikt and lag.nr == r.nr
					and (not r.delegasjon or lag.delegasjon == r.delegasjon) then
					for _, bidrag in ipairs(r.bidrag) do table.insert(lag.bidrag, bidrag) end
				else
					mw.addWarning('Uklart lag eller medalje for ' .. r.deltaker .. ' i ' .. id)
				end
			end
		end
	end
	if mangler > 0 then mw.addWarning('Mangler entydig delegasjon for ' .. mangler .. ' medaljer. Disse utelates fra landstall.') end
	return ut
end

local function refs(ctx, rad, skrevet)
	local ut = {}
	skrevet = skrevet or {}
	for _, bidrag in ipairs(rad.bidrag) do
		ut[#ut + 1] = kilde.lagRefTagger(ctx.frame, bidrag.st, {
			kontekst = ctx.kilder, qid = rad.id, pid = bidrag.pid, skrevet = skrevet,
		})
	end
	return table.concat(ut)
end

local function deltakere(r)
	if not r.lag or #r.medlemmer == 0 then return lenke(r.deltaker) end
	local ut = {}
	for _, id in ipairs(r.medlemmer) do table.insert(ut, lenke(id)) end
	return table.concat(ut, ', ')
end

local function resultat(r)
	local sn = k.kvalifikator(r.st, { 'P2781', 'P2043' })
	local verdi = sn and fmt.formaterSnak(sn, sn.property == 'P2781' and 'varighet' or 'mengde')
	local tekst = verdi and verdi.tekst or ''
	for _, merke in ipairs(k.kvalifikatorer(r.st, 'P1552')) do
		local m = sport.merke(merke)
		if m then tekst = tekst .. ' ' .. m.tekst end
	end
	return tekst
end

local function rad(tbl, celler, topp)
	local tr = tbl:tag('tr')
	for i, tekst in ipairs(celler) do
		local celle = tr:tag((topp or i == 1) and 'th' or 'td')
		if topp or i == 1 then celle:attr('scope', topp and 'col' or 'row') end
		celle:wikitext(tostring(tekst))
	end
end

local function liste(tbl, rader, ctx)
	rad(tbl, { 'Medalje', 'Utøvere', 'Øvelse', 'Resultat', 'Dato', 'Kilder' }, true)
	table.sort(rader, function(a, b)
		if a.nr ~= b.nr then return a.nr < b.nr end
		if a.id ~= b.id then return a.id < b.id end
		return a.deltaker < b.deltaker
	end)
	for _, r in ipairs(rader) do
		local tid = utvalg.foerste(r.id, 'P585', ctx.krev) or utvalg.foerste(r.id, 'P582', ctx.krev)
		local dag = tid and dato.formaterTid(k.snakVerdi(tid.mainsnak))
		rad(tbl, { navn[r.nr], deltakere(r), lenke(r.id), resultat(r), dag or '', refs(ctx, r) })
	end
end

local function oversikt(tbl, rader, ctx)
	rad(tbl, { 'Øvelse', 'Gull', 'Sølv', 'Bronse' }, true)
	local orden, grupper = {}, {}
	for _, r in ipairs(rader) do
		if not grupper[r.id] then
			grupper[r.id] = { {}, {}, {} }
			table.insert(orden, r.id)
		end
		local land = r.delegasjon and (not r.lag or #r.medlemmer > 0) and ('<br>' .. lenke(r.delegasjon)) or ''
		local res = resultat(r)
		local resDel = (res and res ~= '') and ('<br>' .. res) or ''
		table.insert(grupper[r.id][r.nr], deltakere(r) .. land .. resDel .. refs(ctx, r))
	end
	for _, id in ipairs(orden) do
		local celler = { lenke(id) }
		for _, gruppe in ipairs(grupper[id]) do table.insert(celler, table.concat(gruppe, '<hr>')) end
		rad(tbl, celler)
	end
end

local function statistikk(tbl, rader, ctx)
	local land, orden = {}, {}
	for _, r in ipairs(rader) do
		local id = r.delegasjon
		if id then
			if not land[id] then
				land[id] = { 0, 0, 0, id = id, navn = mw.ustring.lower(k.hentEtikettRen(id) or id), refs = {} }
				table.insert(orden, land[id])
			end
			local l = land[id]
			l[r.nr] = l[r.nr] + 1
			table.insert(l.refs, r)
		end
	end
	if #orden == 0 then return 'Ingen medaljer med entydig delegasjon.' end
	table.sort(orden, function(a, b)
		for i = 1, 3 do if a[i] ~= b[i] then return a[i] > b[i] end end
		if a.navn ~= b.navn then return a.navn < b.navn end
		return a.id < b.id
	end)
	rad(tbl, { 'Plass', 'Delegasjon', 'Gull', 'Sølv', 'Bronse', 'Totalt', 'Kilder' }, true)
	local plassering, sist
	for i, l in ipairs(orden) do
		local key = table.concat(l, '/')
		if sist ~= key then plassering, sist = i, key end
		local kilder, skrevet = {}, {}
		for _, r in ipairs(l.refs) do table.insert(kilder, refs(ctx, r, skrevet)) end
		rad(tbl, { plassering, lenke(l.id), l[1], l[2], l[3], l[1]+l[2]+l[3], table.concat(kilder) })
	end
end

local function vis(frame, tegn)
	local a = def.lesArgumenter(frame, { posisjonelle = true })
	local pos1 = frame.args[1] and mw.text.trim(tostring(frame.args[1])) or nil
	if pos1 == '' then pos1 = nil end
	local id = a.qid or a[1] or pos1
	if not id or id == '' then id = k.sideElement() end
	if not id or not id:match('^Q[1-9]%d*$') then return 'Velg et gyldig Wikidata-element.' end
	local ctx = { frame = frame, klasser = {}, utgave = id, krev = a.kun_kildebelagt == 'ja',
		rang = a.bruk_plassering == 'ja', kilder = kilde.nyKontekst(id) }
	if tegn == liste then
		local utgaver = ider(id, 'P1344')
		if #utgaver ~= 1 then return 'Forventet ett mesterskap (P1344) for delegasjonen.' end
		ctx.delegasjon, ctx.utgave = id, utgaver[1]
	end
	for q in (a.klasse or a.class or ''):gmatch('[^,%s]+') do
		if not q:match('^Q[1-9]%d*$') then return 'Ugyldig konkurranseklasse.' end
		ctx.klasser[q] = true
	end
	local rader = hent(ctx)
	if #rader == 0 then return 'Ingen medaljer funnet.' end
	local tbl = mw.html.create('table'):addClass('wikitable sortable wd-tabell')
	local ut = tegn(tbl, rader, ctx)
	if ut then return ut end
	return frame:extensionTag('templatestyles', '', { src = 'Modul:Tabell/styles.css' }) .. tostring(tbl)
end

--- Viser medaljene til én delegasjon. Bruk delegasjonens Q-ID i qid, for eksempel Q140779254.
function p.liste(frame) return vis(frame, liste) end
--- Viser medaljevinnerne i hver øvelse. Angi mesterskapet i qid.
function p.oversikt(frame) return vis(frame, oversikt) end
--- Summerer gull, sølv og bronse for hver delegasjon. En stafettseier gir én gullmedalje.
function p.statistikk(frame) return vis(frame, statistikk) end
return p
