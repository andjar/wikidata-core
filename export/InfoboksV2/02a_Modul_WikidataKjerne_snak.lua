-- Modul:WikidataKjerne/snak
-- I Wikibase kalles en egenskap med tilhørende verdi for en «snak». I et utsagn
-- om folketall er selve folketallet én slik opplysning og måledatoen en annen.
-- Funksjonene leser data vi allerede har hentet. Dato- og navnemodulene bruker dem
-- direkte for å unngå at modulene må laste hverandre.

local p = {}

local function somListe(v)
	if v == nil then return {} end
	return type(v) == 'table' and v or { v }
end

--- Gir den opprinnelige verdien. Både «ukjent verdi» og «ingen verdi» gir nil.
-- Bruk kjerne.lesSnakVerdi hvis du trenger å skille mellom dem.
function p.verdi(snak)
	if type(snak) == 'table' and (snak.snaktype or 'value') == 'value' and snak.datavalue then
		return snak.datavalue.value
	end
	return nil
end

--- Gir ID-en (for eksempel Q585) hvis verdien viser til et element eller en egenskap, ellers nil.
function p.id(snak)
	local v = p.verdi(snak)
	return type(v) == 'table' and v.id or nil
end

--- Gir tallet som tekst uten innledende plusstegn. «+20.30» blir «20.30».
function p.belop(snak)
	local v = p.verdi(snak)
	if type(v) == 'table' and v.amount ~= nil then
		return (tostring(v.amount):gsub('^%+', ''))
	end
	if type(v) == 'number' then return tostring(v) end
	if type(v) == 'string' and tonumber(v) then return (v:gsub('^%+', '')) end
	return nil
end

--- Gjør verdien om til et tall, eller gir nil hvis den ikke kan leses som et tall.
function p.tall(snak)
	local b = p.belop(snak)
	return b and tonumber(b) or nil
end

--- Gir Q-ID-en til måleenheten. En mengde uten måleenhet gir nil.
function p.enhet(snak)
	local v = p.verdi(snak)
	local uri = type(v) == 'table' and v.unit
	return uri and tostring(uri):match('(Q%d+)$') or nil
end

--- Henter alle kvalifikatorene for én egenskap. Med en liste av egenskaper får du
-- bare treffene for den første som finnes. Rekkefølgen i listen avgjør hvilken det blir.
-- @param utsagn table
-- @param pids string|table 'P2043' eller { 'P2043', 'P2781' }
-- @return table En tom liste hvis ingen av egenskapene finnes.
function p.kvalifikatorer(utsagn, pids)
	local q = type(utsagn) == 'table' and utsagn.qualifiers
	if not q then return {} end
	for _, pid in ipairs(somListe(pids)) do
		local liste = q[pid]
		if liste and #liste > 0 then
			return liste
		end
	end
	return {}
end

--- Gir den første kvalifikatoren som passer, eller nil. Se kvalifikatorer.
function p.kvalifikator(utsagn, pids)
	return p.kvalifikatorer(utsagn, pids)[1]
end

--- Leser bare den første kvalifikatoren. Hvis den mangler eller ikke har en kjent verdi, får du nil.
function p.kvalifikatorVerdi(utsagn, pids)
	return p.verdi(p.kvalifikator(utsagn, pids))
end

--- Gir ID-ene som kvalifikatorene viser til, i samme rekkefølge som i utsagnet.
function p.kvalifikatorIder(utsagn, pids)
	local ut = {}
	for _, sn in ipairs(p.kvalifikatorer(utsagn, pids)) do
		local id = p.id(sn)
		if id then table.insert(ut, id) end
	end
	return ut
end

--- Lager en nøkkel for å sammenligne verdier før vi runder av tall eller henter etiketter.
function p.noekkel(sn)
	local v = p.verdi(sn)
	if v == nil then return sn and sn.snaktype or 'missing' end
	if type(v) ~= 'table' then return type(v) .. ':' .. tostring(v) end
	if v.id then return v.id end
	if v.time then
		return table.concat({ v.time, v.precision or 11, v.calendarmodel or '' }, ':')
	end
	if v.amount then return p.belop(sn) .. ':' .. tostring(v.unit or '1') end
	if v.text then return (v.language or '') .. ':' .. v.text end
	return mw.text.jsonEncode(v)
end

return p
