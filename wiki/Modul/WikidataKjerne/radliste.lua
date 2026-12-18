-- Samme utvalg og formatering som for tabeller. Bare malforfatteren kan velge
-- radmal i oppskriften. Tekst fra Wikidata sendes som ferdig formaterte verdier.
local p = {}

function p.vis(rader, felt, visFelt, ctx, mal)
	if #rader == 0 then return nil end
	local ut = {}
	for _, rad in ipairs(rader) do
		local args, deler = { qid = rad.element }, {}
		for _, kol in ipairs(felt) do
			local tekst = visFelt(kol, rad, ctx) or ''
			args[kol.id] = tekst
			if tekst ~= '' and kol.id ~= 'kilder' then table.insert(deler, tekst) end
		end
		if mal then
			table.insert(ut, ctx.frame:expandTemplate{ title = mal, args = args })
		elseif #deler > 0 or (args.kilder and args.kilder ~= '') then
			table.insert(ut, '* ' .. table.concat(deler, ' – ') .. (args.kilder or ''))
		end
	end
	if #ut > 0 then return table.concat(ut, '\n') end
end

return p
