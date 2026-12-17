-- En indeks gir kandidater. P50, P131 eller P629 må fremdeles peke på sidens element.
local indeks = require('Modul:WikidataKjerne/dataside')
local kjerne = require('Modul:WikidataKjerne')
local dato = require('Modul:WikidataKjerne/dato')
local utvalg = require('Modul:WikidataKjerne/utvalg')
local egenskaper = require('Modul:WikidataKjerne/egenskaper')
local M = { radkilder = {}, behandlere = {} }

function M.radkilder.indeks(ctx)
	local sider = {}
	local standard = 'Mal:Wikidataindeks/' .. ctx.def.rader.egenskap .. '/' .. ctx.qid
	for side in (ctx.args.data or standard):gmatch('[^,]+') do
		table.insert(sider, mw.text.trim(side))
	end
	local items, ids = indeks.les(sider)
	if not items then
		ctx.kategori('Wikidataindekser med feil')
		return nil, kjerne.rensTekst(ids)
	end
	local kandidater = {}
	for _, id in ipairs(ids) do
		local item = items[id]
		if item.grupper[ctx.qid] and (#item.propOrder == 0 or item.props[ctx.def.rader.egenskap]) then
			table.insert(kandidater, id)
		end
	end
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

-- Ett verk per rad, også ved gjentatte forfatterutsagn. Skill verk fra utgaver.
function M.behandlere.unike(rader, ctx)
	local ut, sett = {}, {}
	for _, rad in ipairs(rader) do
		local id = rad.element
		local erUtgave = ctx.def.rader.egenskap == 'P50' and kjerne.snakId(
			(kjerne.hentBesteUtsagn(id, 'P629')[1] or {}).mainsnak)
		local riktigType = ctx.def.rader.egenskap ~= 'P131' or erBygning(id, ctx)
		if not sett[id] and not erUtgave and riktigType then
			sett[id] = true
			if ctx.def.rader.egenskap ~= 'P131' then
				local spec = egenskaper.felt('utgivelsesår').wikidata
				if ctx.krevKilde then spec.kilde = 'krev' end
				local gruppe = utvalg.utvalg(id, spec)[1]
				local tid = gruppe and kjerne.snakVerdi(gruppe.utsagn[1].mainsnak)
				rad.tid = dato.tilSorteringsNoekkel(tid)
			end
			table.insert(ut, rad)
		end
	end
	table.sort(ut, function(a, b)
		if a.tid ~= b.tid then
			if a.tid == '' then return false end
			if b.tid == '' then return true end
			return a.tid < b.tid
		end
		return a.element < b.element
	end)
	return ut
end
return M
