-- Bearbeidet fra https://no.wikipedia.org/w/index.php?oldid=26033140 (CC BY-SA 4.0), se ATTRIBUTION.md
-- Modul:Datoside/person
-- Fødsler og dødsfall som en kompakt liste:
--   * [[Alice White]] (78), amerikansk skuespiller<ref>…</ref>
-- Med fødekart=ja vises også et kart over fødesteder (P19) eller dødssteder (P20).

local M = {}

-- Alder på datoen, bare når fødselsdatoen har dagspresisjon.
local function ageAt(ctx, qid)
	return require('Modul:WikidataKjerne/dato').beregnAlder(ctx.best(qid, 'P569'), {
		time = '+' .. ctx.iso .. 'T00:00:00Z', precision = 11,
	})
end

function M.render(entries, ctx, sec)
	ctx.sortByLabel(entries)
	local isDeath = sec.egenskaper and sec.egenskaper.P570
	local placeProp = isDeath and 'P20' or 'P19'
	local lines, features = {}, {}

	for _, e in ipairs(entries) do
		local line = '* ' .. ctx.name(e)
		if isDeath then
			local age = ageAt(ctx, e.qid)
			if age then line = line .. ' (' .. age .. ')' end
		end
		local desc = ctx.description(e.qid)
		if desc then line = line .. ', ' .. desc end
		local kalMerke = ctx.kalenderMerke and ctx.kalenderMerke(e) or ''
		line = line .. kalMerke .. ctx.refs(e) .. ctx.edit(e)
		lines[#lines + 1] = line

		if ctx.args['fødekart'] == 'ja' then
			local place = ctx.bestIds(e.qid, placeProp)[1]
			local lat, lon
			if place then lat, lon = ctx.coords(place) end
			if lat then
				table.insert(features, {
					lat = lat, lon = lon,
					title = ctx.name(e),
					description = (isDeath and 'Døde i ' or 'Født i ') .. ctx.linked(place),
					symbol = isDeath and 'cross' or 'star',
					color = isDeath and '#555555' or '#3366cc',
				})
			end
		end
	end

	local map = ctx.map(features, {
		text = isDeath and 'Dødssteder' or 'Fødesteder',
		width = 300, height = 220,
	})
	if map ~= '' then map = map .. '\n' end
	return map .. table.concat(lines, '\n')
end

return M
