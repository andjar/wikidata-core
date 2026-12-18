-- Modul:WikidataKjerne/snak
-- Små, avhengighetsfrie lesere for snaks og kvalifikatorer. Brukes av hele kjernen (også dato og navn,
-- som ikke kan laste Modul:WikidataKjerne uten sirkulær require) og av motorene. Modul:WikidataKjerne
-- eksporterer de samme funksjonene, så moduler utenfor kjernen kan bruke kjerne.snakId osv.
--
-- Ingen av funksjonene gjør Wikidata-oppslag; de leser bare tabeller som allerede er hentet.

local p = {}

local function somListe(v)
	if v == nil then return {} end
	return type(v) == 'table' and v or { v }
end

--- Verdien i en snak med snaktype 'value' (tabell eller streng), ellers nil.
-- «Ukjent verdi» (somevalue) og «ingen verdi» (novalue) gir nil; bruk snak.snaktype eller
-- kjerne.lesSnakVerdi når de skal skilles fra hverandre.
function p.verdi(snak)
	if type(snak) == 'table' and (snak.snaktype or 'value') == 'value' and snak.datavalue then
		return snak.datavalue.value
	end
	return nil
end

--- Element-ID (Q…/P…) for en snak med elementverdi, ellers nil.
function p.id(snak)
	local v = p.verdi(snak)
	return type(v) == 'table' and v.id or nil
end

--- Beløpet i en mengde som streng uten «+» (Wikidatas egne siffer beholdes: «20.30» forblir «20.30»).
function p.belop(snak)
	local v = p.verdi(snak)
	if type(v) == 'table' and v.amount ~= nil then
		return (tostring(v.amount):gsub('^%+', ''))
	end
	if type(v) == 'number' then return tostring(v) end
	if type(v) == 'string' and tonumber(v) then return (v:gsub('^%+', '')) end
	return nil
end

--- Tallverdien i en mengde (eller en tallstreng), ellers nil.
function p.tall(snak)
	local b = p.belop(snak)
	return b and tonumber(b) or nil
end

--- Enhetens Q-ID for en mengde («1» = uten enhet gir nil).
function p.enhet(snak)
	local v = p.verdi(snak)
	local uri = type(v) == 'table' and v.unit
	return uri and tostring(uri):match('(Q%d+)$') or nil
end

--- Alle kvalifikator-snaks for den første egenskapen i `pids` som finnes på utsagnet.
-- @param utsagn table
-- @param pids string|table 'P2043' eller { 'P2043', 'P2781' } (første som finnes vinner)
-- @return table liste med snaks (tom hvis ingen)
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

--- Første kvalifikator-snak (se kvalifikatorer), eller nil.
function p.kvalifikator(utsagn, pids)
	return p.kvalifikatorer(utsagn, pids)[1]
end

--- Verdien i første kvalifikator-snak; nil hvis den er ukjent/ingen verdi eller mangler.
-- Samme regel som før i dato/navn/kjerne: bare den første snaken ses på.
function p.kvalifikatorVerdi(utsagn, pids)
	return p.verdi(p.kvalifikator(utsagn, pids))
end

--- Element-ID-ene i alle kvalifikator-snaks med elementverdi, i rekkefølge.
function p.kvalifikatorIder(utsagn, pids)
	local ut = {}
	for _, sn in ipairs(p.kvalifikatorer(utsagn, pids)) do
		local id = p.id(sn)
		if id then table.insert(ut, id) end
	end
	return ut
end

--- Sammenlign råverdier uten lokal avrunding eller etiketter.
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
