-- Finn elementene først. Sjekk deretter hvert utsagn mot Wikidata før vi lager rader.
local dataside = require('Modul:WikidataKjerne/dataside')
local utvalg = require('Modul:WikidataKjerne/utvalg')
local p = {}

local function ider(tekst)
	local liste = {}
	if not tekst then return liste end
	for id in tekst:gmatch('[^,%s]+') do
		if not id:match('^Q[1-9]%d*$') then return nil end
		table.insert(liste, id)
	end
	if #liste > 0 then return liste end
end

local MAKS_KLASSER = 3

--- Finnes siden? getContent er ikke et dyrt kall, og lenken gjør at artikkelen
-- oppdateres når siden blir opprettet.
function p.finnes(side)
	local t = mw.title.new(side)
	return t ~= nil and t:getContent() ~= nil
end

--- Felles datasider for klassene til gruppen (P31), i rekkefølge:
-- Mal:Wikidataindeks/v1/<pid>/klasse/<klasse>. Høyst tre klasser per gruppe.
function p.klassesider(gruppe, pid)
	local sider = {}
	for _, st in ipairs(require('Modul:WikidataKjerne').hentBesteUtsagn(gruppe, 'P31')) do
		local klasse = st.mainsnak and st.mainsnak.snaktype == 'value'
			and st.mainsnak.datavalue and st.mainsnak.datavalue.value.id
		if klasse and #sider < MAKS_KLASSER then
			table.insert(sider, 'Mal:Wikidataindeks/v1/' .. pid .. '/klasse/' .. klasse)
		end
	end
	return sider
end

--- Leser en indeks, en liste med Q-ID-er eller begge deler. Rekkefølgen følger
-- datasiden, deretter eventuelle tillegg fra artikkelen. Utelatelser gjelder begge.
function p.finn(gruppe, pid, opt)
	opt = opt or {}
	local ekstra, utelat = ider(opt.elementer), ider(opt.utelat)
	if not ekstra or not utelat then return nil, 'Bruk Q-ID-er i elementer og utelat.' end
	local ut, sett, indeks = {}, {}, nil
	for _, id in ipairs(utelat) do sett[id] = true end
	local function leggTil(id)
		if not sett[id] then
			sett[id] = true
			table.insert(ut, { element = id, egenskap = pid })
		end
	end
	if not opt.data and not opt.elementer then return nil, 'Oppgi elementer eller en dataside i data.' end
	if opt.data then
		local sider = {}
		for side in opt.data:gmatch('[^,]+') do
			table.insert(sider, mw.text.trim(side))
		end
		local feil
		indeks, feil = dataside.hent(sider, {
			type = 'relasjon', gruppe = gruppe, egenskap = pid, tidsregel = opt.tidsregel,
			dato = opt.dato, fra = opt.fra, til = opt.til,
		})
		if not indeks then return nil, feil, { feil = feil } end
		for _, id in ipairs(indeks.orden) do
			local stier = indeks.elementer[id].grupper[gruppe]
			if stier and stier[pid] then leggTil(id) end
		end
	end
	for _, id in ipairs(ekstra) do leggTil(id) end
	return ut, nil, indeks
end

--- Én rad per utsagn. To perioder for samme person må beholde hver sin kilde.
-- Når vi ber om én rad per element, skal vi aldri gjette hvilken periode som er riktig.
function p.rader(elementer, spec, tid, radtype)
	local rader, usikre, tvetydige = {}, 0, 0
	local valg = {
		property = spec.property, hvor = spec.hvor, utenKvalifikator = spec.utenKvalifikator,
		kilde = spec.kilde, velg = spec.velg or 'alle', rang = tid and 'alle' or spec.rang or 'beste',
	}
	local eksempel = {}
	for _, el in ipairs(elementer) do
		local kandidat = type(el) == 'table' and el or { element = el }
		local treff, antall = utvalg.treff(kandidat, valg, { tid = tid, utelat = spec.utelat })
		usikre = usikre + antall
		if antall > 0 then eksempel.usikker = eksempel.usikker or kandidat.element end
		if radtype == 'element' and #treff > 1 then
			tvetydige = tvetydige + 1
			eksempel.tvetydig = eksempel.tvetydig or kandidat.element
		else
			for _, fakta in ipairs(treff) do
				fakta.felt = {}
				table.insert(rader, fakta)
			end
		end
	end
	if spec.sorter and #rader > 1 then
		local utsagn, perUtsagn = {}, {}
		for i, r in ipairs(rader) do utsagn[i] = r.utsagn; perUtsagn[r.utsagn] = r end
		local sortert = utvalg.sorterEtterKvalifikator(utsagn, spec.sorter)
		for i, st in ipairs(sortert) do rader[i] = perUtsagn[st] end
	end
	return rader, usikre, tvetydige, eksempel
end

return p
