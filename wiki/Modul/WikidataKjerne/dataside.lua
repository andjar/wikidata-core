-- Listeria finner elementer som kan passe. Malen må sjekke utsagnene på Wikidata på nytt.
local indeks = require('Modul:WikidataKjerne/indeks')
local p = { nokkel = indeks.nokkel }
local function varsel(tekst)
	if mw.addWarning then mw.addWarning('Wikidataindeks: ' .. tekst) end
end

--- Leser alle kall til radmalen på én side. Bruk navngitte parametre uten andre malkall
-- inni. Ved feil får du nil og en forklaring. Den eldre /radmal kan hoppe over ugyldige rader.
local function lesRader(side, mal, automatisk)
	local t = mw.title.new(side)
	local tekst = t and t:getContent()
	if not tekst then return nil, 'fant ikke datasiden ' .. side end
	tekst = tekst:gsub('<!%-%-.-%-%->', ''):gsub('<nowiki[^>]*>.-</nowiki>', '')
	local rader = {}
	-- Tell også påbegynte rader som ikke kan leses av mønsteret nedenfor.
	local antall, format = 0, nil
	for navn in tekst:gmatch('{{%s*([^{}|]-)%s*[|}]') do
		if automatisk and navn:match('^Wikidataindeks/v%d+$') and navn ~= 'Wikidataindeks/v1' then
			return nil, 'ukjent versjon på ' .. side
		end
		if navn == mal or (automatisk and (navn == 'Wikidataindeks/v1' or navn == 'Wikidataindeks/rad'
			or navn == 'Datoside/radmal')) then
			if format and navn ~= format then return nil, 'ulike radformater på ' .. side end
			format, antall = navn, antall + 1
		end
	end
	if format and format ~= mal and format ~= 'Wikidataindeks/v1' then
		return nil, 'feil radmal på ' .. side
	end
	mal = format or mal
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
	return rader, nil, mal
end

function p.rader(side, mal)
	local rader, feil = lesRader(side, mal)
	if not rader then return nil, feil end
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

--- Leser den gamle ordførerlisten for kommunen kid. Gir en liste over personer og
-- et filter for vervene deres, eller nil hvis kommunen mangler.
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

-- Behold gruppene selv om samme element dukker opp i flere av dem.
local function leggTil(resultat, gruppe, kandidat)
	local id, sti = kandidat.element, kandidat.sti
	local it = resultat.elementer[id]
	if not it then
		it = { qid = id, classes = {}, grupper = {}, props = {}, propOrder = {} }
		resultat.elementer[id] = it
		table.insert(resultat.orden, id)
	end
	if not it.grupper[gruppe] then
		it.grupper[gruppe] = {}
		table.insert(it.classes, gruppe)
	end
	it.grupper[gruppe][sti or '*'] = true
	if sti and not it.props[sti] then
		it.props[sti] = true
		table.insert(it.propOrder, sti)
	end
end

local function lesSide(resultat, side, mal, opt)
	local rader, feil, format = lesRader(side, mal, true)
	if not rader then return feil end
	local v1 = format == 'Wikidataindeks/v1'
	local forste, grupper = rader[1], {}
	local info = { side = side, format = format, tom = true, utdatert = false }
	for _, rad in ipairs(rader) do
		local lest, problem = indeks.lesRad(rad, format, opt)
		if not lest then return problem .. ' på ' .. side end
		if v1 then
			for _, k in ipairs({ 'type', 'egenskap', 'tidsregel', 'dato', 'fra', 'til' }) do
				if rad[k] ~= forste[k] then return 'ulike utvalg på ' .. side end
				info[k] = rad[k]
			end
			if grupper[lest.gruppe] then return 'gjentatt gruppe på ' .. side end
		end
		grupper[lest.gruppe] = true
		if rad.gyldig_til and rad.gyldig_til < os.date('!%Y-%m-%d') then info.utdatert = true end
		for _, kandidat in ipairs(lest.kandidater) do
			info.tom = false
			leggTil(resultat, lest.gruppe, kandidat)
		end
	end
	if v1 and opt.gruppe and not grupper[opt.gruppe] then return 'mangler ønsket gruppe på ' .. side end
	if info.utdatert then
		resultat.utdatert = true
		varsel('utdatert dataside ' .. mw.text.nowiki(side))
	end
	table.insert(resultat.sider, info)
end

--- Gir én samlet indeks med status per side. En feil avbryter hele lesingen.
function p.hent(sider, mal, opt)
	if type(sider) == 'string' then sider = { sider } end
	if not sider or #sider == 0 then return nil, 'mangler dataside' end
	if mal == 'Datoside/radmal' and not (opt and opt.type) then
		opt = { type = 'hendelser', dato = opt and opt.dato }
	end
	local resultat = { elementer = {}, orden = {}, sider = {}, utdatert = false }
	for _, side in ipairs(sider) do
		local feil = lesSide(resultat, side, mal or 'Wikidataindeks/rad', opt or {})
		if feil then return nil, feil end
	end
	return resultat
end

--- Behold returverdiene for eldre brukere av leseren.
function p.les(sider, mal, opt)
	local resultat, feil = p.hent(sider, mal, opt)
	if not resultat then return nil, feil end
	return resultat.elementer, resultat.orden
end

return p
