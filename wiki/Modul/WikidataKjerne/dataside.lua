-- Les rader fra kildeteksten uten å utvide malkall i dataene.
local indeks = require('Modul:WikidataKjerne/indeks')
local p = {}
local RADMAL = 'Wikidataindeks/v1'

-- MediaWiki skiller ikke mellom «Mal:Wikidataindeks/v1», «wikidataindeks/v1» og
-- «Wikidataindeks/v1». Gjør det samme her, så ingen rader blir oversett.
local function malnavn(navn)
	navn = mw.text.trim((navn:gsub('_', ' '):gsub('%s+', ' ')))
	navn = navn:gsub('^[Mm][Aa][Ll]%s*:%s*', ''):gsub('^[Tt]emplate%s*:%s*', '')
	return mw.ustring.upper(mw.ustring.sub(navn, 1, 1)) .. mw.ustring.sub(navn, 2)
end

--- Leser flate, navngitte parametre. Avvis hele siden ved ufullstendige rader.
function p.rader(side, mal)
	mal = malnavn(mal)
	local t = mw.title.new(side)
	local tekst = t and t:getContent()
	if not tekst then return nil, 'fant ikke datasiden ' .. side end
	tekst = tekst:gsub('<!%-%-.-%-%->', ''):gsub('<nowiki[^>]*>.-</nowiki>', '')
	local rader, antall = {}, 0
	for raatNavn in tekst:gmatch('{{%s*([^{}|]-)%s*[|}]') do
		local navn = malnavn(raatNavn)
		if navn == mal then
			antall = antall + 1
		elseif mal == RADMAL and (navn:match('^Wikidataindeks/v%d+$') or navn == 'Wikidataindeks/rad'
			or navn == 'Datoside/radmal') then
			return nil, 'ukjent radformat på ' .. side
		end
	end
	for raatNavn, kropp in tekst:gmatch('{{%s*([^{}|]-)%s*(|[^{}]-)}}') do
		if malnavn(raatNavn) == mal then
			local rad = {}
			for del in kropp:gmatch('|([^|]*)') do
				local k, v = del:match('^%s*([^=]-)%s*=%s*(.-)%s*$')
				if not k or k == '' or rad[k] ~= nil then return nil, 'ugyldig rad i ' .. side end
				rad[k] = v
			end
			table.insert(rader, rad)
		end
	end
	if antall ~= #rader then return nil, 'ufullstendig rad i ' .. side end
	if #rader == 0 then return nil, 'ingen lesbare rader i ' .. side end
	return rader
end

-- Behold gruppene selv om samme element dukker opp i flere av dem.
local function leggTil(resultat, gruppe, kandidat)
	local id, sti = kandidat.element, kandidat.sti
	local it = resultat.elementer[id]
	if not it then
		it = { classes = {}, grupper = {}, stier = {}, kandidater = {} }
		resultat.elementer[id] = it
		table.insert(resultat.orden, id)
	end
	if not it.grupper[gruppe] then
		it.grupper[gruppe] = {}
		table.insert(it.classes, gruppe)
	end
	it.grupper[gruppe][sti] = true
	if not it.stier[sti] then
		it.stier[sti] = true
		table.insert(it.kandidater, kandidat)
	end
end

local function lesSide(resultat, side, opt)
	local rader, feil = p.rader(side, RADMAL)
	if not rader then return feil end
	local forste, grupper = rader[1], {}
	local info = { side = side, tom = true, utdatert = false }
	for _, rad in ipairs(rader) do
		local lest, problem = indeks.lesRad(rad, opt)
		if not lest then return problem .. ' på ' .. side end
		for _, k in ipairs({ 'type', 'egenskap', 'tidsregel', 'dato', 'fra', 'til' }) do
			if rad[k] ~= forste[k] then return 'ulike utvalg på ' .. side end
			info[k] = rad[k]
		end
		if grupper[lest.gruppe] then return 'gjentatt gruppe på ' .. side end
		grupper[lest.gruppe] = true
		resultat.grupper[lest.gruppe] = true
		if rad.gyldig_til and rad.gyldig_til < os.date('!%Y-%m-%d') then info.utdatert = true end
		for _, kandidat in ipairs(lest.kandidater) do
			info.tom = false
			leggTil(resultat, lest.gruppe, kandidat)
		end
	end
	if info.utdatert then
		resultat.utdatert = true
		mw.addWarning('Wikidataindeks: utdatert dataside ' .. mw.text.nowiki(side))
	end
	table.insert(resultat.sider, info)
end

--- Gir én samlet indeks med status per side. En feil avbryter hele lesingen.
function p.hent(sider, opt)
	if type(sider) == 'string' then sider = { sider } end
	if not sider or #sider == 0 then return nil, 'mangler dataside' end
	opt = opt or {}
	local resultat = { elementer = {}, orden = {}, sider = {}, grupper = {}, utdatert = false }
	for _, side in ipairs(sider) do
		local feil = lesSide(resultat, side, opt)
		if feil then return nil, feil end
	end
	-- En stor indeks kan deles på flere sider. Gruppen må stå på minst én av dem.
	if opt.gruppe and not resultat.grupper[opt.gruppe] then
		return nil, 'mangler ønsket gruppe på ' .. table.concat(sider, ', ')
	end
	return resultat
end

return p
