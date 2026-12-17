-- Bearbeidet fra https://no.wikipedia.org/w/index.php?oldid=26033145 (CC BY-SA 4.0), se ATTRIBUTION.md
-- Modul:Datoside/annet
-- Enkel liste for verk og alt som ikke passer andre steder:
--   * [[X]] ble utgitt – beskrivelse<ref>…</ref>

local M = {}

function M.render(entries, ctx, sec)
	ctx.sortByLabel(entries)
	local lines = {}
	for _, e in ipairs(entries) do
		local line = '* ' .. ctx.name(e) .. ' ' .. ctx.phrase(e.prop)
		if e.prop == 'P577' then
			local land = {}
			for _, id in ipairs(require('Modul:WikidataKjerne/snak').kvalifikatorIder(e.st, 'P291')) do
				table.insert(land, ctx.linked(id))
			end
			if #land > 0 then line = line .. ' i ' .. table.concat(land, ', ') end
		end
		local desc = ctx.description(e.qid)
		if desc then line = line .. ' – ' .. desc end
		lines[#lines + 1] = line .. ctx.refs(e) .. ctx.edit(e)
	end
	return table.concat(lines, '\n')
end

return M
