-- Modul:WikidataKjerne/utvalg
-- Velg hvilke utsagn malen skal vise. Vi sjekker kildene først når vi vet
-- hvilke utsagn som passer til feltet og kan bli aktuelle i hver gruppe.
local kjerne = require('Modul:WikidataKjerne')
local kilde = require('Modul:WikidataKjerne/kilde')
local dato = require('Modul:WikidataKjerne/dato')
local tidsutvalg = require('Modul:WikidataKjerne/tidsutvalg')

local p = {}
local snak = require('Modul:WikidataKjerne/snak')

--- Samler verdien, datoen og det opprinnelige utsagnet slik at vi kan vise riktig kilde.
-- Oppgi datoPid for å lese datoen fra en kvalifikator. Med vurder = true får du vite
-- om kilden kan brukes (ok), er avvist eller mangler (ukildebelagt). Ellers er
-- kildestatus «ikke_vurdert».
function p.fakta(qid, pid, st, datoPid, vurder)
	local tid = datoPid and snak.kvalifikatorVerdi(st, datoPid)
	local status = 'ikke_vurdert'
	if vurder then
		status = kilde.harGyldigKilde(st) and 'ok'
			or (#(st.references or {}) > 0 and 'avvist' or 'ukildebelagt')
	end
	return {
		element = qid, egenskap = pid, utsagn = st, verdi = snak.verdi(st.mainsnak),
		tidspunkt = tid, presisjon = (dato.parsTid(tid) or {}).presisjon or 0,
		kildestatus = status, opprinnelse = 'wikidata',
	}
end

--- Gir det første utsagnet med kjent verdi blant dem med best rang. Sett krev til true
-- for å kreve kilde også når feltet ikke viser fotnoter, for eksempel for et bilde.
function p.foerste(qid, pid, krev)
	for _, st in ipairs(kjerne.hentBesteUtsagn(qid, pid)) do
		if snak.verdi(st.mainsnak) ~= nil and (not krev or kilde.harGyldigKilde(st)) then return st end
	end
end

local function kvalVerdier(s, pid)
	local ut = {}
	for _, sn in ipairs(kjerne.kvalifikatorer(s, pid)) do
		local sv = kjerne.lesSnakVerdi(sn)
		if sv.snaktype == 'value' then
			local v = sv.verdi
			if type(v) == 'table' then
				if v.time then
					table.insert(ut, dato.tilSorteringsNoekkel(v))
				else
					table.insert(ut, v.id or v.text or tostring(v))
				end
			else
				table.insert(ut, v)
			end
		end
	end
	return ut
end

local function kvalSortNoekkel(s, pid)
	for _, sn in ipairs(kjerne.kvalifikatorer(s, pid)) do
		local sv = kjerne.lesSnakVerdi(sn)
		if sv.snaktype == 'value' then
			local v = sv.verdi
			if type(v) == 'table' and v.time then
				return dato.tilSorteringsNoekkel(v)
			elseif type(v) == 'table' then
				return tostring(v.id or v.text or '')
			else
				return tostring(v or '')
			end
		end
	end
	return ''
end

local function iListe(v, liste)
	if type(liste) ~= 'table' then
		return v == liste
	end
	for _, x in ipairs(liste) do
		if x == v then return true end
	end
	return false
end

local viaCache = {}
local function harVia(qid, pid, maal)
	if not kjerne.erGyldigId(qid) or not kjerne.erGyldigId(pid) then
		return false
	end
	local key = qid .. ':' .. pid .. ':' .. maal
	if viaCache[key] == nil then
		viaCache[key] = false
		for _, s in ipairs(kjerne.hentBesteUtsagn(qid, pid)) do
			local sv = kjerne.lesSnakVerdi(s.mainsnak)
			if sv.snaktype == 'value' and type(sv.verdi) == 'table' and sv.verdi.id == maal then
				viaCache[key] = true
				break
			end
		end
	end
	return viaCache[key]
end

local function passerHvor(s, hvor)
	for noekkel, regel in pairs(hvor or {}) do
		if noekkel == 'verdi' then
			-- Hovedverdien må være ett av de oppgitte elementene (f.eks. P39 = «ordfører i X»)
			if not iListe(kjerne.snakId(s.mainsnak), regel) then
				return false
			end
		elseif noekkel == 'språk' then
			local sv = kjerne.lesSnakVerdi(s.mainsnak)
			if sv.snaktype ~= 'value' or type(sv.verdi) ~= 'table' or not iListe(sv.verdi.language, regel) then
				return false
			end
		elseif regel == false or regel == true then
			-- Spør om kvalifikatoren finnes. «Ukjent verdi» (somevalue) teller som angitt: en sluttdato som
			-- er ukjent betyr at perioden er over, så utsagnet er ikke gjeldende. «Ingen verdi» teller ikke.
			local finnes = false
			for _, sn in ipairs(kjerne.kvalifikatorer(s, noekkel)) do
				if sn.snaktype ~= 'novalue' then
					finnes = true
					break
				end
			end
			if finnes ~= regel then return false end
		else
			local verdier = kvalVerdier(s, noekkel)
			if type(regel) == 'table' and regel.via then
				local funnet = false
				for _, v in ipairs(verdier) do
					if harVia(v, regel.via, regel.er) then
						funnet = true
						break
					end
				end
				if not funnet then return false end
			else
				local funnet = false
				for _, v in ipairs(verdier) do
					if iListe(v, regel) then
						funnet = true
						break
					end
				end
				if not funnet then return false end
			end
		end
	end
	return true
end

local function velgFra(liste, velg, opt)
	opt = opt or {}
	local krevKilde = opt.krevKilde == true

	if type(velg) == 'number' and velg <= 0 then return {} end
	if velg == 'alle' then
		if not krevKilde then
			return liste
		end
		local ut = {}
		for _, s in ipairs(liste) do
			if kilde.harGyldigKilde(s) then
				table.insert(ut, s)
			end
		end
		return ut
	end

	local kvalPid = type(velg) == 'table' and (velg.nyeste or velg.eldste) or nil
	local nyest = type(velg) == 'table' and (velg.nyeste ~= nil) or false

	-- 1. Sorter kandidater etter rang og kvalifikator UTEN å lese referanser ennå
	local rader = {}
	for i, s in ipairs(liste) do
		local tStr = kvalPid and kvalSortNoekkel(s, kvalPid) or ''
		table.insert(rader, {
			s = s,
			idx = i,
			pref = (s.rank == 'preferred'),
			harDato = (tStr ~= ''),
			t = tStr,
		})
	end
	table.sort(rader, function(a, b)
		if a.pref ~= b.pref then return a.pref end
		if kvalPid then
			-- Daterte utsagn skal alltid slå udaterte, både ved nyeste og eldste
			if a.harDato ~= b.harDato then return a.harDato end
			if a.t ~= b.t then
				if nyest then return a.t > b.t else return a.t < b.t end
			end
		end
		return a.idx < b.idx
	end)

	if type(velg) == 'number' then
		local ut = {}
		for _, x in ipairs(rader) do
			if (not krevKilde) or kilde.harGyldigKilde(x.s) then
				table.insert(ut, x.s)
				if #ut >= velg then break end
			end
		end
		return ut
	end

	if #rader == 0 then
		return {}
	end

	-- 2. Gå nivå for nivå og vurder kilder først når det faktisk trengs (sparer entity-oppslag)
	local i = 1
	while i <= #rader do
		local nivPref = rader[i].pref
		local nivHarDato = rader[i].harDato
		local nivT = rader[i].t
		local j = i
		while j < #rader and rader[j + 1].pref == nivPref and rader[j + 1].harDato == nivHarDato and rader[j + 1].t == nivT do
			j = j + 1
		end

		local godkjente = {}
		local trengerScore = krevKilde or (j > i)
		for k = i, j do
			local r = rader[k]
			local sc = trengerScore and kilde.besteScore(r.s) or nil
			r.harKilde = (sc ~= nil)
			r.sc = sc or 999999
			if (not krevKilde) or r.harKilde then
				table.insert(godkjente, r)
			end
		end

		if #godkjente > 0 then
			table.sort(godkjente, function(a, b)
				if a.harKilde ~= b.harKilde then return a.harKilde end
				if a.sc ~= b.sc then return a.sc < b.sc end
				return a.idx < b.idx
			end)
			local settVerdier = {}
			local unikeKonkurrenter = {}
			for _, g in ipairs(godkjente) do
				local noekkel = snak.noekkel(g.s.mainsnak)
				if not settVerdier[noekkel] then
					settVerdier[noekkel] = true
					table.insert(unikeKonkurrenter, g.s)
				end
			end

			if #unikeKonkurrenter > 1 then
				opt.konfliktFunnet = true
				if opt.sporing then
					opt.sporing.motstridendeWikidata = true
				end
				local modus = opt.konflikt or 'beste_kilde'
				if modus == 'vis_alle' then
					return unikeKonkurrenter
				elseif modus == 'skjul' then
					return {}
				end
			end
			return unikeKonkurrenter[1] and { unikeKonkurrenter[1] } or {}
		end

		i = j + 1
	end

	return {}
end

--- Sorterer etter en kvalifikator. Like verdier beholder rekkefølgen. Manglende verdier kommer sist.
-- @param spec table { kvalifikator = 'P1352' | { … }, tall = true, synkende = false }
local function sorterEtterKvalifikator(liste, spec)
	local rader = {}
	for i, s in ipairs(liste) do
		local noekkel
		if spec.tall then
			noekkel = kjerne.snakTall(kjerne.kvalifikator(s, spec.kvalifikator))
		else
			local sn = kjerne.kvalifikator(s, spec.kvalifikator)
			local v = kjerne.snakVerdi(sn)
			if type(v) == 'table' and v.time then
				noekkel = dato.tilSorteringsNoekkel(v)
			elseif v ~= nil then
				noekkel = tostring(type(v) == 'table' and (v.id or v.text or v.amount) or v)
			end
		end
		table.insert(rader, { s = s, idx = i, k = noekkel })
	end
	table.sort(rader, function(a, b)
		if (a.k == nil) ~= (b.k == nil) then return a.k ~= nil end
		if a.k ~= nil and a.k ~= b.k then
			if spec.synkende then return a.k > b.k end
			return a.k < b.k
		end
		return a.idx < b.idx
	end)
	local ut = {}
	for i, r in ipairs(rader) do ut[i] = r.s end
	return ut
end
p.sorterEtterKvalifikator = sorterEtterKvalifikator

--- Velger utsagn for én egenskap. For å hente siste kjente folketall for hele området
-- kan du bruke utvalg('Q585', egenskaper.felt('befolkning').wikidata).
-- @param qid string|nil Elementet opplysningene gjelder.
-- @param spec table Regler for feltet. property angir egenskapen.
--   rang = 'beste' begrenser søket til beste rang. Med 'alle' tar vi også med normal
--   rang selv om det finnes foretrukne utsagn. Foreldede utsagn tas aldri med.
--   hvor = { P582 = false } utelater utsagn med sluttdato. grupper angir hvilken
--   kvalifikator vi grupperer etter. velg og kilde gjelder innenfor hver gruppe.
--   sorter = { kvalifikator = 'P1352', tall = true } sorterer de valgte utsagnene
--   etter plassering. Utsagn uten plassering kommer sist.
-- @param injiserteUtsagn table|nil Bruk disse utsagnene i stedet for å slå dem opp.
-- @return table Liste over grupper med feltene gruppe, utsagn og konflikt. Grupper
--   uten valgte utsagn er utelatt. Uten gruppering er gruppe lik nil.
function p.utvalg(qid, spec, injiserteUtsagn, filter)
	local utsagn = injiserteUtsagn
	if not utsagn then
		if not kjerne.erGyldigId(qid) or not kjerne.erGyldigId(spec.property) then
			return {}
		end
		local trengerAlle = (spec.velg == 'alle')
			or (spec.hvor ~= nil)
			or (spec.grupper ~= nil)
			or (type(spec.velg) == 'table' and (spec.velg.nyeste or spec.velg.eldste))
		if spec.rang == 'beste' then
			trengerAlle = false
		elseif spec.rang == 'alle' then
			trengerAlle = true
		end
		if trengerAlle then
			utsagn = kjerne.hentAlleUtsagn(qid, spec.property)
		else
			utsagn = kjerne.hentBesteUtsagn(qid, spec.property)
		end
	end

	local krevKilde = (spec.kilde == 'krev')
	local grupper, rekkefoelge = {}, {}

	for _, s in ipairs(utsagn or {}) do
		local sv = kjerne.lesSnakVerdi(s.mainsnak)
		local godkjentSnak = (sv.snaktype == 'value') or (spec.godtaSomevalue and sv.snaktype == 'somevalue')
		-- Filtrer på `hvor` FØR kildesjekk slik at forkastede utsagn ikke laster kildemeta
		if s.rank ~= 'deprecated' and godkjentSnak
			and not (filter and filter.utelat and filter.utelat[s.id])
			and (not spec.utenKvalifikator or #snak.kvalifikatorer(s, spec.utenKvalifikator) == 0)
			and passerHvor(s, spec.hvor)
			and (not filter or not filter.dag or filter.sjekkDag(s)) then
			local g = spec.grupper and kvalVerdier(s, spec.grupper)[1] or '_'
			if not grupper[g] then
				grupper[g] = {}
				table.insert(rekkefoelge, g)
			end
			table.insert(grupper[g], s)
		end
	end

	-- Respekter eksplisitt visningsrekkefølge på grupper (f.eks. fastlandet før Svalbard)
	if spec.gruppeRekkefolge and #rekkefoelge > 1 then
		local prioritert = {}
		local sett = {}
		for _, g in ipairs(spec.gruppeRekkefolge) do
			if grupper[g] and not sett[g] then
				table.insert(prioritert, g)
				sett[g] = true
			end
		end
		for _, g in ipairs(rekkefoelge) do
			if not sett[g] then table.insert(prioritert, g) end
		end
		rekkefoelge = prioritert
	end

	local ut = {}
	for _, g in ipairs(rekkefoelge) do
		local valg = {
			krevKilde = krevKilde,
			konflikt = spec.konflikt,
			sporing = spec.sporing,
		}
		local aktuelle = grupper[g]
		if filter and filter.tid then
			local antall
			aktuelle, antall = tidsutvalg.filtrer(aktuelle, filter.tid, krevKilde and kilde.harGyldigKilde or nil)
			filter.usikre = filter.usikre + antall
			valg.krevKilde = false  -- allerede sjekket før valg av siste tidspunkt
		end
		local valgte = velgFra(aktuelle, spec.velg or 'beste', valg)
		if spec.sorter and #valgte > 1 then
			valgte = sorterEtterKvalifikator(valgte, spec.sorter)
		end
		if #valgte > 0 then
			table.insert(ut, {
				gruppe = (g ~= '_') and g or nil,
				utsagn = valgte,
				konflikt = valg.konfliktFunnet or false,
			})
		end
	end
	return ut
end

--- Gjør artikkelens unntak om til et oppslagssett før vi går gjennom kandidatene.
function p.unntak(tekst)
	local sett = {}
	for nokkel in (tekst or ''):gmatch('[^,%s]+') do sett[nokkel] = true end
	return sett
end

--- Velger utsagn for én kandidat, uavhengig av hvor elementet ble funnet.
-- Beholder gruppe og opprinnelig utsagn helt til visningen lager fotnotene.
-- Kandidatens gruppe er gruppen i indeksen. En feltgruppe kommer fra spec.grupper.
function p.treff(kandidat, spec, opt)
	local id, sti = kandidat.element, kandidat.sti or spec.property
	local pid, kval = sti:match('^(P%d+):(P%d+)$')
	pid = pid or sti
	if pid ~= spec.property then error('Egenskapen stemmer ikke med kandidaten.') end
	local ut = {}
	local filter = { usikre = 0, tid = opt and opt.tid, dag = opt and opt.dag, utelat = opt and opt.utelat }
	if filter.utelat and filter.utelat[id .. '@' .. sti] then return ut, 0 end
	local datoer = {}
	if filter.dag then
		function filter.sjekkDag(st)
			local passer, verdi = tidsutvalg.hendelse(st, kval, filter.dag)
			if passer == nil then filter.usikre = filter.usikre + 1 end
			if passer then datoer[st] = verdi end
			return passer
		end
	end
	for _, gruppe in ipairs(p.utvalg(id, spec, nil, filter)) do
		for _, st in ipairs(gruppe.utsagn) do
			local fakta = p.fakta(id, pid, st, not filter.dag and 'P585' or nil, false)
			if spec.kilde == 'krev' then fakta.kildestatus = 'ok' end
			if datoer[st] then
				fakta.tidspunkt, fakta.presisjon = datoer[st], datoer[st].precision
			end
			fakta.sti, fakta.gruppe, fakta.feltgruppe = sti, kandidat.gruppe, gruppe.gruppe
			fakta.grupper = kandidat.grupper
			fakta.konflikt = gruppe.konflikt
			table.insert(ut, fakta)
		end
	end
	return ut, filter.usikre
end

function p.nullstillCache()
	viaCache = {}
end

return p
