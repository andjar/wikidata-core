-- Bearbeidet fra https://no.wikipedia.org/w/index.php?oldid=26033142 (CC BY-SA 4.0), se ATTRIBUTION.md
-- Modul:Datoside/hendelse
-- Hendelser som en tabell med bilde, beskrivelse og sted, og et kart der
-- nummeret på kartet svarer til nummeret i tabellen.

local M = {}

local MAX_IMAGES_WIDTH = '80x60px'

-- «startet (til 27. februar 1983)» osv.
local function whatHappened(ctx, e)
	if e.prop == 'P585' then return nil end
	local text = ctx.phrase(e.prop)
	if e.prop == 'P580' then
		local stop = ctx.fmtDate(ctx.best(e.qid, 'P582'))
		if stop then text = text .. ' (varte til ' .. stop .. ')' end
	elseif e.prop == 'P582' then
		local start = ctx.fmtDate(ctx.best(e.qid, 'P580'))
		if start then text = text .. ' (startet ' .. start .. ')' end
	end
	return text
end

-- Sted: P276, ellers P131, pluss land (P17) når det ikke allerede er med.
local function placeText(ctx, qid)
	local places = ctx.bestIds(qid, 'P276')
	if #places == 0 then places = ctx.bestIds(qid, 'P131') end
	local parts, seen = {}, {}
	for i = 1, math.min(#places, 2) do
		parts[#parts + 1] = ctx.linked(places[i])
		seen[places[i]] = true
	end
	local country = ctx.bestIds(qid, 'P17')[1]
	if country and not seen[country] then parts[#parts + 1] = ctx.linked(country) end
	return table.concat(parts, ', ')
end

function M.render(entries, ctx, sec)
	ctx.sortByLabel(entries)
	local showMap = ctx.args.kart ~= 'nei'

	local showImage = false
	for _, e in ipairs(entries) do
		if ctx.best(e.qid, 'P18') then showImage = true break end
	end

	local features = {}
	local tbl = mw.html.create('table'):addClass('wikitable'):addClass('datoside-hendelser')
	local hr = tbl:tag('tr')
	hr:tag('th'):wikitext('Nr.')
	if showImage then hr:tag('th'):wikitext('Bilde') end
	hr:tag('th'):wikitext('Hendelse')
	hr:tag('th'):wikitext('Sted')

	for i, e in ipairs(entries) do
		local tr = tbl:tag('tr')
		tr:tag('td'):css('text-align', 'center'):wikitext(i)

		if showImage then
			local img = ctx.best(e.qid, 'P18')
			img = type(img) == 'string' and img:gsub('[|%[%]{}<>\r\n]', '') or nil
			tr:tag('td'):css('text-align', 'center')
				:wikitext(img and ('[[Fil:' .. img .. '|' .. MAX_IMAGES_WIDTH .. '|' .. e.item.label .. ']]') or '')
		end

		local text = ctx.name(e, true)
		local what = whatHappened(ctx, e)
		if what then text = text .. ' ' .. what end
		local kalMerke = ctx.kalenderMerke and ctx.kalenderMerke(e) or ''
		text = text .. kalMerke .. ctx.refs(e) .. ctx.edit(e)
		local desc = ctx.description(e.qid)
		if desc then text = text .. '<br><small>' .. desc .. '</small>' end
		tr:tag('td'):wikitext(text)

		tr:tag('td'):wikitext(placeText(ctx, e.qid))

		if showMap and i <= 99 then
			local lat, lon = ctx.coords(e.qid, { 'P276' })
			if lat then
				table.insert(features, {
					lat = lat, lon = lon,
					title = ctx.name(e),
					description = desc,
					symbol = tostring(i),
				})
			end
		end
	end

	local map = showMap and ctx.map(features, { text = 'Hendelser ' .. ctx.dateText }) or ''
	if map ~= '' then map = map .. '\n' end
	return map .. tostring(tbl)
end

return M
