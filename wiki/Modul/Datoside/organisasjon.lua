-- Bearbeidet fra https://no.wikipedia.org/w/index.php?oldid=26033143 (CC BY-SA 4.0), se ATTRIBUTION.md
-- Modul:Datoside/organisasjon
-- Organisasjoner, steder og byggverk som ble opprettet, avviklet, åpnet osv.
-- Gruppert etter egenskap. Er det mange av samme klasse (f.eks. kommuner som
-- ble slått sammen 1. januar), vises de på én linje.

local M = {}

local GROUP_MIN = 3
local ORDER = { P571 = 1, P1619 = 2, P576 = 3, P3999 = 4 }
local HEADINGS = { P571 = 'Opprettet', P576 = 'Avviklet', P1619 = 'Åpnet', P3999 = 'Stengt' }

local function headingFor(ctx, prop)
	return HEADINGS[prop] or mw.getContentLanguage():ucfirst(ctx.phrase(prop))
end

local function joinList(items)
	if #items <= 1 then return items[1] or '' end
	return table.concat(items, ', ', 1, #items - 1) .. ' og ' .. items[#items]
end

function M.render(entries, ctx, sec)
	ctx.sortByLabel(entries)

	-- Grupper etter egenskap
	local byProp, props = {}, {}
	for _, e in ipairs(entries) do
		if not byProp[e.prop] then
			byProp[e.prop] = {}
			props[#props + 1] = e.prop
		end
		table.insert(byProp[e.prop], e)
	end
	table.sort(props, function(a, b)
		local oa, ob = ORDER[a] or 99, ORDER[b] or 99
		if oa ~= ob then return oa < ob end
		return a < b
	end)

	local out = {}
	for _, prop in ipairs(props) do
		local list = byProp[prop]
		out[#out + 1] = ';' .. headingFor(ctx, prop)

		-- Tell opp første klasse per element
		local byClass, classOrder = {}, {}
		for _, e in ipairs(list) do
			local cls = e.item.classes[1] or 'Q35120'
			if not byClass[cls] then
				byClass[cls] = {}
				classOrder[#classOrder + 1] = cls
			end
			table.insert(byClass[cls], e)
		end

		local singles = {}
		for _, cls in ipairs(classOrder) do
			local group = byClass[cls]
			if #group >= GROUP_MIN then
				local names = {}
				for _, e in ipairs(group) do
					local kalMerke = ctx.kalenderMerke and ctx.kalenderMerke(e) or ''
					names[#names + 1] = ctx.name(e) .. kalMerke .. ctx.refs(e)
				end
				out[#out + 1] = '* ' .. joinList(names) .. " (''" .. (ctx.label(cls) or cls) .. "'')"
			else
				for _, e in ipairs(group) do singles[#singles + 1] = e end
			end
		end
		ctx.sortByLabel(singles)
		for _, e in ipairs(singles) do
			local line = '* ' .. ctx.name(e)
			local desc = ctx.description(e.qid)
			if desc then line = line .. ', ' .. desc end
			local kalMerke = ctx.kalenderMerke and ctx.kalenderMerke(e) or ''
			out[#out + 1] = line .. kalMerke .. ctx.refs(e) .. ctx.edit(e)
		end
	end
	return table.concat(out, '\n')
end

return M
