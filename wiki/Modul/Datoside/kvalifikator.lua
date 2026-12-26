-- Bearbeidet fra https://no.wikipedia.org/w/index.php?oldid=26097250 (CC BY-SA 4.0), se ATTRIBUTION.md
-- Modul:Datoside/kvalifikator
-- Datoer som er kvalifikatorer på et utsagn, f.eks. når noen tiltrådte en
-- stilling (P39 med P580) eller mottok en pris (P166 med P585).
-- Start og slutt samme dag slås sammen når Wikidata knytter dem til hverandre:
--   * [[Jonas Gahr Støre]] tok over for [[Erna Solberg]] som [[statsminister]]
--   * [[Gudbrand Østbye]] gikk fra [[regimentssjef]] til [[brigadesjef]]
-- Flere som fikk samme verdi samme dag, samles på én linje:
--   * [[A]] (for [[Verk 1]]) og [[B]] mottok [[Prisen]]
-- Lange lister foldes sammen:
--   * 22 personer tiltrådte som [[statssekretær]] [vis]
-- Oppsettet (tekst, tillegg, par, symmetrisk, orden) står i Modul:Datoside/typer.

local M = {}

local function joinList(items)
	if #items <= 1 then return items[1] or '' end
	return table.concat(items, ', ', 1, #items - 1) .. ' og ' .. items[#items]
end

-- Verdien til utsagnet som tekst, og Q-ID-en hvis det er et element.
local function valueOf(ctx, e)
	local v = ctx.valueOf(e.st.mainsnak)
	if type(v) == 'table' and v.id then return ctx.linked(v.id), v.id, ctx.label(v.id) or v.id end
	if type(v) == 'table' and v.text then return mw.text.nowiki(v.text), nil, v.text end
	if type(v) == 'string' then return mw.text.nowiki(v), nil, v end
	return nil, nil, ''
end

-- Q-ID-ene i en kvalifikator på utsagnet.
local function qualifierIds(ctx, e, prop)
	local ids = {}
	for _, snak in ipairs((prop and e.st.qualifiers and e.st.qualifiers[prop]) or {}) do
		local v = ctx.valueOf(snak)
		if type(v) == 'table' and v.id then ids[#ids + 1] = v.id end
	end
	return ids
end

local function contains(list, value)
	for _, v in ipairs(list) do
		if v == value then return true end
	end
	return false
end

-- «(etterfulgte [[X]])» ut fra andre kvalifikatorer på utsagnene.
local function extras(ctx, entries, cfg)
	local parts = {}
	for _, ex in ipairs(cfg.tillegg or {}) do
		for _, e in ipairs(entries) do
			for _, id in ipairs(qualifierIds(ctx, e, ex.egenskap)) do
				local text = ex.tekst .. ' ' .. ctx.linked(id)
				if not contains(parts, text) then parts[#parts + 1] = text end
			end
		end
	end
	if #parts == 0 then return '' end
	return ' (' .. table.concat(parts, ', ') .. ')'
end

-- Setter inn $verdi, $forrige og $fra.
local function phrase(cfg, values)
	return ((cfg.tekst or '$verdi'):gsub('%$(%a+)', function(name) return values[name] or '' end))
end

-- Samle kildene til alle utsagn som underbygger den ferdige teksten.
local function alleKilder(ctx, entries)
	local ut, sett = {}, {}
	for _, e in ipairs(entries) do
		ut[#ut + 1] = ctx.refs(e, sett)
	end
	return table.concat(ut)
end

-- Samme dato-egenskap og samme verdi hører til samme gruppe.
local function groupKey(prop, e)
	return prop .. '|' .. (e.vId or e.vText or '')
end

-- Slår sammen start og slutt for én startegenskap (f.eks. P39:P580).
-- Brukte oppføringer får e.used = true. Returnerer ferdige sammenslåinger:
-- { cfg =, e = oppføringen som navngis, refs = { oppføringer }, values = { … } }
local function pair(ctx, startProp, startCfg, byProp, isLarge)
	local par = startCfg.par
	local starts, ends = byProp[startProp] or {}, byProp[par.slutt] or {}
	local merged = {}
	local function add(cfg, s, refs, values)
		merged[#merged + 1] = { cfg = cfg, e = s, refs = refs, values = values or {} }
	end

	-- Ett utsagn som både starter og slutter i dag
	if par.bareDenneDagen then
		for _, s in ipairs(starts) do
			for _, t in ipairs(ends) do
				if not s.used and not t.used and s.st.id and s.st.id == t.st.id then
					s.used, t.used = true, true
					add(par.bareDenneDagen, s, { s })
				end
			end
		end
	end

	-- X tok over for Y som Z. Bare når Wikidata sier det (P1365/P1366).
	if par.etterfolger then
		for _, s in ipairs(starts) do
			if not s.used and s.vId and not isLarge(s) then
				local previous, refs = {}, { s }
				for _, id in ipairs(qualifierIds(ctx, s, par.forrige)) do
					if id ~= s.qid and not contains(previous, id) then previous[#previous + 1] = id end
				end
				for _, t in ipairs(ends) do
					if t.vId == s.vId and t.qid ~= s.qid and not t.used and not isLarge(t)
						and (contains(previous, t.qid) or contains(qualifierIds(ctx, t, par.neste), s.qid)) then
						if not contains(previous, t.qid) then previous[#previous + 1] = t.qid end
						t.taken = true
						refs[#refs + 1] = t
					end
				end
				if #previous > 0 then
					s.used = true
					local names = {}
					for _, id in ipairs(previous) do names[#names + 1] = ctx.linked(id) end
					add(par.etterfolger, s, refs, { forrige = joinList(names) })
				end
			end
		end
		-- Merkes til slutt, så to etterfølgere kan dele samme forgjenger
		for _, t in ipairs(ends) do
			if t.taken then t.used = true end
		end
	end

	-- Samme element, samme verdi: ny periode
	if par.fortsatte then
		for _, s in ipairs(starts) do
			for _, t in ipairs(ends) do
				if not s.used and not t.used and s.vId and s.qid == t.qid and s.vId == t.vId then
					s.used, t.used = true, true
					add(par.fortsatte, s, { s, t })
				end
			end
		end
	end

	-- Samme element, ny verdi. Bare når det er nøyaktig én av hver igjen, og
	-- ingen av dem har en forgjenger eller etterfølger som ville gått tapt.
	if par.bytte then
		local function remaining(list)
			local count, last = {}, {}
			for _, e in ipairs(list) do
				if not e.used then
					count[e.qid] = (count[e.qid] or 0) + 1
					last[e.qid] = e
				end
			end
			return count, last
		end
		local startCount = remaining(starts)
		local endCount, endLast = remaining(ends)
		for _, s in ipairs(starts) do
			local t = endLast[s.qid]
			if not s.used and t and startCount[s.qid] == 1 and endCount[s.qid] == 1
				and s.vText and t.vText and not isLarge(s) and not isLarge(t)
				and extras(ctx, { s }, s.cfg) == '' and extras(ctx, { t }, t.cfg) == '' then
				s.used, t.used = true, true
				add(par.bytte, s, { s, t }, { fra = t.vText })
			end
		end
	end
	return merged
end

function M.render(entries, ctx, sec)
	ctx.sortByLabel(entries)
	local maxNames = sec.maksNavn or ctx.maksNavn or 10

	-- Forbered oppføringene, og tell hvor mange som deler samme verdi
	local all, byProp, propOrder = {}, {}, {}
	local people, size = {}, {}
	local seenPairs = {}
	for _, e in ipairs(entries) do
		e.cfg = ctx.qualifierConfig(e.prop, e.mainProp)
		e.vText, e.vId, e.vLabel = valueOf(ctx, e)
		local skip = false
		if e.cfg.symmetrisk and e.vId then
			local a, b = e.qid, e.vId
			if b < a then a, b = b, a end
			local pairKey = e.prop .. a .. b
			skip = seenPairs[pairKey]
			if skip then
				table.insert(skip.refs, e)
			else
				e.refs = { e }
				seenPairs[pairKey] = e
			end
		end
		if not skip then
			all[#all + 1] = e
			if not byProp[e.prop] then
				byProp[e.prop] = {}
				propOrder[#propOrder + 1] = e.prop
			end
			table.insert(byProp[e.prop], e)
			local gkey = groupKey(e.prop, e)
			if not people[gkey .. '|' .. e.qid] then
				people[gkey .. '|' .. e.qid] = true
				size[gkey] = (size[gkey] or 0) + 1
			end
		end
	end
	-- Lange lister deles ikke opp i én linje per person.
	local function isLarge(e) return size[groupKey(e.prop, e)] > maxNames end

	local groups, order = {}, {}
	local function addTo(gkey, cfg, e, refs, values)
		local g = groups[gkey]
		if not g then
			g = { key = gkey, cfg = cfg, values = values, vLabel = e.vLabel, people = {}, byQid = {} }
			groups[gkey] = g
			order[#order + 1] = g
		end
		-- Samme person to ganger på samme linje vises én gang
		local person = g.byQid[e.qid]
		if not person then
			person = { e = e, entries = {}, refs = {} }
			g.byQid[e.qid] = person
			g.people[#g.people + 1] = person
		end
		table.insert(person.entries, e)
		for _, r in ipairs(refs) do table.insert(person.refs, r) end
	end

	for _, prop in ipairs(propOrder) do
		local cfg = byProp[prop][1].cfg
		if cfg.par then
			for _, mg in ipairs(pair(ctx, prop, cfg, byProp, isLarge)) do
				mg.values.verdi = mg.e.vText
				local gkey = groupKey(prop .. '|' .. phrase(mg.cfg, mg.values), mg.e)
				addTo(gkey, mg.cfg, mg.e, mg.refs, mg.values)
			end
		end
	end
	for _, e in ipairs(all) do
		if not e.used then addTo(groupKey(e.prop, e), e.cfg, e, e.refs or { e }, { verdi = e.vText }) end
	end

	table.sort(order, function(a, b)
		local oa, ob = a.cfg.orden or 99, b.cfg.orden or 99
		if oa ~= ob then return oa < ob end
		if a.vLabel ~= b.vLabel then return a.vLabel < b.vLabel end
		return a.key < b.key
	end)

	local lines = {}
	for _, g in ipairs(order) do
		local text = phrase(g.cfg, g.values)
		if #g.people == 1 then
			local person = g.people[1]
			local kalMerke = ctx.kalenderMerke and ctx.kalenderMerke(person.e) or ''
			lines[#lines + 1] = '* ' .. ctx.name(person.e) .. ' ' .. text
				.. extras(ctx, person.entries, g.cfg) .. kalMerke .. alleKilder(ctx, person.refs) .. ctx.edit(person.e)
		else
			local names, onlyPeople = {}, true
			for _, person in ipairs(g.people) do
				if person.e.item.type ~= 'person' then onlyPeople = false end
				local kalMerke = ctx.kalenderMerke and ctx.kalenderMerke(person.e) or ''
				names[#names + 1] = ctx.name(person.e) .. extras(ctx, person.entries, g.cfg)
					.. kalMerke .. alleKilder(ctx, person.refs) .. ctx.edit(person.e)
			end
			if #names > maxNames then
				lines[#lines + 1] = '* <div class="mw-collapsible mw-collapsed">' .. #names
					.. (onlyPeople and ' personer ' or ' ') .. text
					.. '<div class="mw-collapsible-content">' .. joinList(names) .. '</div></div>'
			else
				lines[#lines + 1] = '* ' .. joinList(names) .. ' ' .. text
			end
		end
	end
	return table.concat(lines, '\n')
end

return M
