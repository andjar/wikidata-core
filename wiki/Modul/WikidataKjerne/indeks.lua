-- Kontroller én gruppe før leseren slår sammen flere rader eller datasider.
local tid = require('Modul:WikidataKjerne/tidsutvalg')
local p = {}

local felter = {
	type = true, gruppe = true, egenskap = true, tidsregel = true,
	dato = true, fra = true, til = true, gyldig_til = true,
	antall = true, nokler = true, liste = true,
}

--- Deler Q333@P39:P580 i Q333 og P39:P580. Eldre lister kan ha en Q-ID alene.
function p.nokkel(s)
	local q, sti = s:match('^(Q[1-9]%d*)@(.+)$')
	if not q then return s:match('^Q[1-9]%d*$') end
	if sti:match('^P[1-9]%d*$') or sti:match('^P[1-9]%d*:P[1-9]%d*$') then return q, sti end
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
function p.lesRad(rad, format, opt)
	local v1 = format == 'Wikidataindeks/v1'
	if v1 then
		local feil = sjekkV1(rad, opt)
		if feil then return nil, feil end
	end
	local gruppe = rad.gruppe or rad.kid
	if not gruppe or not gruppe:match('^Q[1-9]%d*$') then return nil, 'ugyldig gruppe' end
	if not v1 and rad.dato and (gruppe == opt.gruppe or opt.type == 'hendelser') then
		if rad.dato ~= opt.dato or (opt.tidsregel and opt.tidsregel ~= 'på_dato'
			and opt.tidsregel ~= 'hendelse_på') then return nil, 'datasiden gjelder en annen dato' end
	end
	if rad.gyldig_til and not tid.dag(rad.gyldig_til) then return nil, 'ugyldig utløpsdato' end

	local elementer, sett, n, nokler = {}, {}, 0, {}
	for token in (rad.liste or ''):gmatch('%S+') do
		local id, sti = p.nokkel(token)
		if not id or (not sti and (v1 or format == 'Datoside/radmal')) then
			return nil, 'ugyldig nøkkel'
		end
		if v1 and rad.type == 'relasjon' and sti ~= rad.egenskap then
			return nil, 'nøkkelen har feil egenskap'
		end
		if not elementer[id] then elementer[id] = true; n = n + 1 end
		if v1 and sett[token] then return nil, 'samme nøkkel står flere ganger' end
		sett[token] = true
		table.insert(nokler, { element = id, sti = sti })
	end
	if (v1 or rad.antall or n == 0) and rad.antall ~= tostring(n) then
		return nil, 'feil antall elementer'
	end
	if (v1 or rad.nokler) and rad.nokler ~= tostring(#nokler) then return nil, 'feil antall nøkler' end
	return { gruppe = gruppe, kandidater = nokler }
end

return p
