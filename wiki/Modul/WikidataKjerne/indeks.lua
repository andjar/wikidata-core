-- Kontroller én gruppe før leseren slår sammen flere rader eller datasider.
local tid = require('Modul:WikidataKjerne/tidsutvalg')
local p = {}

local felter = {
	type = true, gruppe = true, egenskap = true, tidsregel = true,
	dato = true, fra = true, til = true, gyldig_til = true,
	antall = true, nokler = true, liste = true,
}

--- Del nøkkelen én gang. Behold hele stien til bruk i redaksjonelle unntak.
function p.nokkel(s)
	local id, sti = s:match('^(Q[1-9]%d*)@(.+)$')
	if not id then return nil end
	local pid, kval = sti:match('^(P[1-9]%d*):(P[1-9]%d*)$')
	pid = pid or sti:match('^P[1-9]%d*$')
	if pid then return { element = id, sti = sti, egenskap = pid, kvalifikator = kval } end
end

local function sjekkV1(rad, opt)
	for felt in pairs(rad) do
		if not felter[felt] then return 'ukjent felt i v1' end
	end
	if rad.type ~= 'relasjon' and rad.type ~= 'hendelser' then return 'ugyldig type' end
	if (opt.type and rad.type ~= opt.type) or (opt.egenskap and rad.type ~= 'relasjon') then return 'feil type dataside' end
	if rad.type == 'hendelser' then
		if rad.egenskap or rad.tidsregel or rad.fra or rad.til or not tid.dag(rad.dato) then
			return 'hendelser krever én gyldig dato'
		end
	elseif not rad.egenskap or not rad.egenskap:match('^P[1-9]%d*$') then
		return 'ugyldig egenskap'
	elseif opt.egenskap and rad.egenskap ~= opt.egenskap then
		return 'datasiden gjelder en annen egenskap'
	elseif rad.tidsregel then
		local valg, feil = tid.les(rad.tidsregel, rad)
		if not valg then return feil end
		if (opt.egenskap or opt.type or opt.tidsregel) and opt.tidsregel ~= rad.tidsregel then return 'feil tidsregel' end
	elseif rad.dato or rad.fra or rad.til then
		return 'datoer krever en tidsregel'
	end
	-- Udaterte relasjoner kan brukes til flere tidsrom. Et avgrenset søk
	-- må dekke samme tidsrom med samme regel som den aktuelle oppskriften.
	if opt.type or opt.egenskap or opt.dato or opt.fra or opt.til or opt.tidsregel then
		if rad.dato and opt.dato ~= rad.dato then return 'datasiden gjelder en annen dato' end
		if rad.fra and (opt.fra ~= rad.fra or opt.til ~= rad.til) then return 'feil tidsrom' end
	end
end

--- Kontroller omfang og tellinger. Listeria utelater tomme parametre.
-- Bare uttrykkelige nuller kan erstatte en tom liste.
function p.lesRad(rad, opt)
	local feil = sjekkV1(rad, opt)
	if feil then return nil, feil end
	local gruppe = rad.gruppe
	if not gruppe or not gruppe:match('^Q[1-9]%d*$') then return nil, 'ugyldig gruppe' end
	if rad.gyldig_til and not tid.dag(rad.gyldig_til) then return nil, 'ugyldig utløpsdato' end

	local elementer, sett, n, nokler = {}, {}, 0, {}
	for token in (rad.liste or ''):gmatch('%S+') do
		local kandidat = p.nokkel(token)
		if not kandidat then return nil, 'ugyldig nøkkel' end
		local id, sti = kandidat.element, kandidat.sti
		if rad.type == 'relasjon' and sti ~= rad.egenskap then
			return nil, 'nøkkelen har feil egenskap'
		end
		if not elementer[id] then elementer[id] = true; n = n + 1 end
		if sett[token] then return nil, 'samme nøkkel står flere ganger' end
		sett[token] = true
		table.insert(nokler, kandidat)
	end
	if rad.antall ~= tostring(n) then
		return nil, 'feil antall elementer'
	end
	if rad.nokler ~= tostring(#nokler) then return nil, 'feil antall nøkler' end
	return { gruppe = gruppe, kandidater = nokler }
end

return p
