-- Hver rad må ha et utsagn som viser til elementet vi lager listen for.
local samling = require('Modul:WikidataKjerne/samling')
local kjerne = require('Modul:WikidataKjerne')
local dato = require('Modul:WikidataKjerne/dato')
local i18n = mw.loadJsonData('Modul:WikidataKjerne/data/i18n.json')
local utvalg = require('Modul:WikidataKjerne/utvalg')
local egenskaper = require('Modul:WikidataKjerne/egenskaper')
local M = { radkilder = {}, behandlere = {} }

local MAKS_KLASSER = 3

local function finnes(side)
	local t = mw.title.new(side)
	return t ~= nil and t:getContent() ~= nil
end

--- Velg dataside når artikkelen ikke oppgir data=. Prøv i denne rekkefølgen:
--   1. siden for en innebygd oppskrift, eller for nøyaktig samme dato eller tidsrom
--      (P54 på dato, P39 i et tidsrom)
--   2. en felles side for klassen til gruppen (P31): Mal:Wikidataindeks/v1/<pid>/klasse/<klasse>,
--      for eksempel én side med alle ordførerverv. Slike sider har ingen datoer og ingen
--      ekstra avgrensning, så de passer for alle tidsrom; Lua filtrerer på datoene.
-- Sider som Mal:Wikidataindeks/v1/P50/<gruppe> kan være avgrenset for én oppskrift, og brukes
-- derfor ikke av andre. Finnes ingen av sidene, velges side 1, så feilmeldingen peker på den.
local function standardside(gruppe, pid, opt)
	local rot = 'Mal:Wikidataindeks/v1/' .. pid
	local side = rot .. '/' .. gruppe
	local kandidater, gammel = {}, nil
	if opt.oppskrift then
		gammel = side
	elseif pid == 'P54' and opt.tidsregel == 'på_dato' and opt.dato then
		gammel = side .. '/' .. opt.dato
	elseif pid == 'P39' and opt.tidsregel == 'overlapper' and opt.fra and opt.til then
		gammel = side .. '/' .. opt.fra .. '/' .. opt.til
	end
	if gammel then table.insert(kandidater, gammel) end
	local antall = 0
	for _, st in ipairs(kjerne.hentBesteUtsagn(gruppe, 'P31')) do
		local klasse = kjerne.snakId(st.mainsnak)
		if klasse and antall < MAKS_KLASSER then
			antall = antall + 1
			table.insert(kandidater, rot .. '/klasse/' .. klasse)
		end
	end
	for _, kandidat in ipairs(kandidater) do
		if finnes(kandidat) then return kandidat end
	end
	return gammel
end

function M.radkilder.indeks(ctx)
	local opt = {
		data = ctx.args.data, elementer = ctx.args.elementer, utelat = ctx.args.utelat,
		dato = ctx.args.dato, fra = ctx.args.fra, til = ctx.args.til,
		oppskrift = ctx.def.rader.behandle,
	}
	-- Uten datoer (rader.tidValgfri) passer bare udaterte datasider.
	if opt.dato or opt.fra or opt.til then opt.tidsregel = ctx.def.rader.tidsregel end
	if not opt.data and not opt.elementer then
		opt.data = standardside(ctx.qid, ctx.def.rader.egenskap, opt)
	end
	local kandidater, feil, indeks = samling.finn(ctx.qid, ctx.def.rader.egenskap, opt)
	if not kandidater then
		if indeks and indeks.feil then ctx.kategori(i18n.kategorier.indeksFeil, true) end
		return nil, kjerne.rensTekst(feil)
	end
	if indeks and indeks.utdatert then ctx.kategori(i18n.kategorier.indeksUtdatert, true) end
	return { elementer = kandidater, hvor = { verdi = ctx.qid } }
end

-- P31 kan være en underklasse. Avgrens ekstra P279-oppslag per tabell.
local function erBygning(id, ctx)
	local treff, grense = kjerne.sjekkInstansAv(id, { 'Q41176' })
	if treff then return true end
	if grense then mw.addWarning('Kunne ikke kontrollere bygningstype for ' .. id); return false end
	ctx.klasser = ctx.klasser or {}
	ctx.budsjett = ctx.budsjett or 50
	local sett, ko = {}, {}
	local function leggTil(qid, pid)
		for _, st in ipairs(kjerne.hentBesteUtsagn(qid, pid)) do
			local q = kjerne.snakId(st.mainsnak)
			if q and not sett[q] then
				sett[q] = true
				table.insert(ko, q)
			end
		end
	end
	leggTil(id, 'P31')
	local i = 1
	while ko[i] and not sett.Q41176 do
		local q = ko[i]
		if not ctx.klasser[q] then
			if ctx.budsjett == 0 then
				mw.addWarning('Ufullstendig kontroll av bygningstyper. Del opp listen.')
				return false
			end
			ctx.budsjett = ctx.budsjett - 1
			ctx.klasser[q] = true
		end
		leggTil(q, 'P279')
		i = i + 1
	end
	return sett.Q41176
end

-- Utvalget har allerede valgt det best belagte utsagnet for hvert element.
local function behold(rader, godta)
	local ut = {}
	for _, rad in ipairs(rader) do
		if godta(rad.element) then table.insert(ut, rad) end
	end
	return ut
end

-- Q-nummer som tall: «Q9» før «Q10».
local function qNummer(id) return tonumber(id:match('%d+')) or 0 end

function M.behandlere.bygninger(rader, ctx)
	local ut = behold(rader, function(id) return erBygning(id, ctx) end)
	-- Alfabetisk etter navn. Leseren kan sortere på andre kolonner i tabellen.
	local navn = {}
	for _, rad in ipairs(ut) do
		navn[rad.element] = mw.ustring.lower(kjerne.hentEtikettRen(rad.element) or rad.element)
	end
	table.sort(ut, function(a, b)
		if navn[a.element] ~= navn[b.element] then return navn[a.element] < navn[b.element] end
		return qNummer(a.element) < qNummer(b.element)
	end)
	return ut
end

function M.behandlere.utgivelser(rader, ctx)
	local spec = egenskaper.felt('utgivelsesår').wikidata
	if ctx.krevKilde then spec.kilde = 'krev' end
	for _, rad in ipairs(rader) do
		local treff = utvalg.treff({ element = rad.element }, spec)[1]
		rad.tid = dato.tilSorteringsNoekkel(treff and treff.verdi)
	end
	table.sort(rader, function(a, b)
		if a.tid == b.tid then return qNummer(a.element) < qNummer(b.element) end
		if a.tid == '' then return false end
		return b.tid == '' or a.tid < b.tid
	end)
	return rader
end

function M.behandlere.bibliografi(rader, ctx)
	local verk = behold(rader, function(id) return not utvalg.foerste(id, 'P629') end)
	return M.behandlere.utgivelser(verk, ctx)
end

return M
