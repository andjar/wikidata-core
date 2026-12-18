-- Listeria leverer kandidater, aldri ferdig verifiserte fakta.
local p = {}
local function varsel(tekst)
	if mw.addWarning then mw.addWarning('Wikidataindeks: ' .. tekst) end
end

-- Avgrenset radformat med navngitte, flate parametre. Ikke en wikitekstparser.
function p.rader(side, mal)
	local t = mw.title.new(side)
	local tekst = t and t:getContent()
	if not tekst then return nil, 'fant ikke datasiden' end
	tekst = tekst:gsub('<!%-%-.-%-%->', ''):gsub('<nowiki[^>]*>.-</nowiki>', '')
	local rader = {}
	-- Tell også påbegynte rader som ikke kan leses av mønsteret nedenfor.
	local antall = 0
	for navn in tekst:gmatch('{{%s*([^{}|]-)%s*|') do
		if navn == mal then antall = antall + 1 end
	end
	for navn, kropp in tekst:gmatch('{{%s*([^{}|]-)%s*(|[^{}]-)}}') do
		if navn == mal then
			local rad, ugyldig = {}, false
			for del in kropp:gmatch('|([^|]*)') do
				local k, v = del:match('^%s*([^=]-)%s*=%s*(.-)%s*$')
				if not k or rad[k] ~= nil then ugyldig = true; break end
				rad[k] = v
			end
			if ugyldig then
				if mal ~= '/radmal' then return nil, 'ugyldig rad i ' .. side end
				varsel('ugyldig rad i ' .. side)
			else table.insert(rader, rad) end
		end
	end
	if mal ~= '/radmal' and antall ~= #rader then return nil, 'ufullstendig rad i ' .. side end
	if #rader == 0 then return nil, 'ingen lesbare rader i ' .. side end
	return rader
end

local function idListe(s)
	if s == nil then return nil end
	local ut, sett = {}, {}
	for q in s:gmatch('%S+') do
		if not q:match('^Q[1-9]%d*$') then return nil end
		if not sett[q] then sett[q] = true; table.insert(ut, q) end
	end
	return ut
end

function p.embeter(side, kid)
	local rader, feil = p.rader(side, '/radmal')
	if not rader then return nil, feil end
	local funnet
	for _, rad in ipairs(rader) do
		if rad.kid == kid then
			local personer, verv = idListe(rad.ordforere), idListe(rad.posisjoner)
			if not personer or not verv or #verv == 0 then
				varsel('mangelfull rad for ' .. kid)
			elseif funnet then
				return nil, 'flere rader for ' .. kid
			else
				funnet = { elementer = personer, hvor = { verdi = verv } }
			end
		end
	end
	return funnet
end

function p.nokkel(s)
	local q, sti = s:match('^(Q[1-9]%d*)@(.+)$')
	if not q then return s:match('^Q[1-9]%d*$') end
	if sti:match('^P[1-9]%d*$') or sti:match('^P[1-9]%d*:P[1-9]%d*$') then return q, sti end
end

-- Slå sammen partisjoner og klasser uten å miste egenskaper eller rekkefølge.
function p.les(sider, mal)
	local elementer, orden = {}, {}
	if type(sider) == 'string' then sider = { sider } end
	if not sider or #sider == 0 then return nil, 'mangler dataside' end
	for _, side in ipairs(sider) do
		local rader, feil = p.rader(side, mal or 'Wikidataindeks/rad')
		if not rader then return nil, feil end
		for _, rad in ipairs(rader) do
			local gruppe = rad.gruppe or rad.kid
			if not gruppe or not gruppe:match('^Q[1-9]%d*$') or not rad.liste then
				return nil, 'ugyldig gruppe eller liste i ' .. side
			end
			if rad.gyldig_til then
				local y, m, d = rad.gyldig_til:match('^(%d%d%d%d)%-(%d%d)%-(%d%d)$')
				local maks = y and require('Modul:WikidataKjerne/dato').dagerIMaaned(tonumber(y), tonumber(m))
				if not maks or tonumber(d) < 1 or tonumber(d) > maks then
					return nil, 'ugyldig utløpsdato i ' .. side
				end
			end
			if rad.gyldig_til and rad.gyldig_til < os.date('!%Y-%m-%d') then
				varsel('utdatert dataside ' .. side)
			end
			local sett, antall = {}, 0
			for token in rad.liste:gmatch('%S+') do
				local id, sti = p.nokkel(token)
				if not id or (mal == 'Datoside/radmal' and not sti) then
					return nil, 'ugyldig nøkkel i ' .. side
				end
				if not sett[id] then sett[id] = true; antall = antall + 1 end
				local it = elementer[id]
				if not it then
					it = { qid = id, classes = {}, grupper = {}, props = {}, propOrder = {} }
					elementer[id] = it
					table.insert(orden, id)
				end
				if not it.grupper[gruppe] then
					it.grupper[gruppe] = {}
					table.insert(it.classes, gruppe)
				end
				-- En nøkkel uten sti gjelder alle egenskaper i akkurat denne gruppen.
				it.grupper[gruppe][sti or '*'] = true
				if sti and not it.props[sti] then
					it.props[sti] = true
					table.insert(it.propOrder, sti)
				end
			end
			if (rad.antall and tonumber(rad.antall) ~= antall) or (antall == 0 and not rad.antall) then
				return nil, 'feil antall elementer i ' .. side
			end
		end
	end
	return elementer, orden
end

return p
