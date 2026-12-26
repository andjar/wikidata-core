-- Bearbeidet fra https://no.wikipedia.org/w/index.php?oldid=26033145 (CC BY-SA 4.0), se ATTRIBUTION.md
-- Modul:Datoside/annet
-- Enkel liste for verk og alt som ikke passer andre steder:
--   * [[X]] ble utgitt – beskrivelse<ref>…</ref>

local M = {}

local SKAPER_EGENSKAPER = { 'P50', 'P57', 'P175' }

local function skaperTekst(ctx, qid)
	for _, pid in ipairs(SKAPER_EGENSKAPER) do
		local ids = ctx.bestIds(qid, pid)
		if #ids > 0 then
			local navn = {}
			for i = 1, math.min(#ids, 3) do
				navn[#navn + 1] = ctx.linked(ids[i])
			end
			return ' av ' .. table.concat(navn, ', ')
		end
	end
	return ''
end

function M.render(entries, ctx, sec)
	ctx.sortByLabel(entries)
	local lines = {}
	for _, e in ipairs(entries) do
		local line = '* ' .. ctx.name(e)
		if e.item.type == 'verk' then
			line = line .. skaperTekst(ctx, e.qid)
		end
		line = line .. ' ' .. ctx.phrase(e.prop)
		if e.prop == 'P577' then
			local land = {}
			for _, id in ipairs(require('Modul:WikidataKjerne/snak').kvalifikatorIder(e.st, 'P291')) do
				table.insert(land, ctx.linked(id))
			end
			if #land > 0 then line = line .. ' i ' .. table.concat(land, ', ') end
		end
		local desc = ctx.description(e.qid)
		if desc then line = line .. ' – ' .. desc end
		local kalMerke = ctx.kalenderMerke and ctx.kalenderMerke(e) or ''
		lines[#lines + 1] = line .. kalMerke .. ctx.refs(e) .. ctx.edit(e)
	end
	return table.concat(lines, '\n')
end

return M
