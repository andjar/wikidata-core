-- Modul:WikidataKjerne/navn
-- Finner navnet et sted eller en institusjon hadde på et bestemt tidspunkt.
-- Kildene til selve navnet tas ikke med i artikkelens referanseliste.
local dato = require('Modul:WikidataKjerne/dato')
local snak = require('Modul:WikidataKjerne/snak')

local p = {}
local oppslag = require('Modul:WikidataKjerne/oppslag')

local SPRAAK_PRIO = require('Modul:WikidataKjerne/sprak').prioritet

local function tidTilIntervall(tidVerdi)
	local parsed = dato.parsTid(tidVerdi)
	if not parsed or parsed.presisjon < 9 then
		return nil
	end
	local sAar = (parsed.fKr and -1 or 1) * parsed.aar
	local lo, hi
	if parsed.presisjon == 9 then
		lo = sAar * 10000 + 101
		hi = sAar * 10000 + 1231
	elseif parsed.presisjon == 10 and parsed.maaned then
		lo = sAar * 10000 + parsed.maaned * 100 + 1
		hi = sAar * 10000 + parsed.maaned * 100 + 31
	else
		local v = sAar * 10000 + (parsed.maaned or 1) * 100 + (parsed.dag or 1)
		lo, hi = v, v
	end
	return {
		tall = lo,
		lo = lo,
		hi = hi,
		aarsPresisjon = (parsed.presisjon == 9),
		maanedPresisjon = (parsed.presisjon == 10),
		aar = sAar,
	}
end

local function kvalTid(s, pid)
	local v = snak.kvalifikatorVerdi(s, pid)
	return v and tidTilIntervall(v) or nil
end

--- Finner datoen vi skal bruke når vi slår opp et historisk navn. Prøver kildene i oppgitt rekkefølge.
-- @param kilder table for eksempel { 'utsagn', 'P569' }
-- @param utsagn table|nil
-- @param artikkelQid string|nil
-- @param kjerne table|nil Modul:WikidataKjerne (sendes inn for å unngå at modulene laster hverandre)
-- @param overstyrTidVerdi table|nil dato i Wikidata-format, for eksempel fra et felt i artikkelen
function p.referansedato(kilder, utsagn, artikkelQid, kjerne, overstyrTidVerdi, krav)
	for _, k in ipairs(kilder or {}) do
		if type(k) == 'table' and k.tid then
			local t = tidTilIntervall(k.tid)
			if t then return t end
		elseif k == 'utsagn' and utsagn then
			local t = kvalTid(utsagn, 'P585') or kvalTid(utsagn, 'P580')
			if t then return t end
		elseif k ~= 'utsagn' and overstyrTidVerdi then
			local t = tidTilIntervall(overstyrTidVerdi)
			if t then return t end
		elseif k ~= 'utsagn' and artikkelQid then
			local stmts = (kjerne or oppslag).hentBesteUtsagn(artikkelQid, k)
			local valgtTid = nil
			for _, st in ipairs(stmts or {}) do
				if (not krav or krav(st)) and st.mainsnak and st.mainsnak.snaktype == 'value' and st.mainsnak.datavalue then
					local t = tidTilIntervall(st.mainsnak.datavalue.value)
					if t then
						if type(st.references) == 'table' and #st.references > 0 then
							return t
						end
						if not valgtTid then
							valgtTid = t
						end
					end
				end
			end
			if valgtTid then
				return valgtTid
			end
		end
	end
	return nil
end

--- Finner historisk navn på `stedQid` som gjaldt på `refDato`.
-- @return string|nil historisk navn (nil = bruk dagens etikett)
-- @return boolean true hvis vi bare kjenner året og navnet ble endret i løpet av det året
function p.navnPaa(stedQid, refDato, kjerne, krav)
	if not stedQid or not refDato then
		return nil, false
	end
	local stmts = (kjerne or oppslag).hentAlleUtsagn(stedQid, 'P1448')
	local beste = nil
	local tvetydig = false

	local lo, hi = refDato.lo, refDato.hi
	if lo == nil or hi == nil then
		if refDato.aarsPresisjon then
			local y = refDato.aar or math.floor(refDato.tall / 10000)
			lo, hi = y * 10000 + 101, y * 10000 + 1231
		else
			lo, hi = refDato.tall, refDato.tall
		end
	end

	for _, s in ipairs(stmts or {}) do
		if (not krav or krav(s)) and s.rank ~= 'deprecated' and s.mainsnak and s.mainsnak.snaktype == 'value' and s.mainsnak.datavalue then
			local v = s.mainsnak.datavalue.value
			local prio = type(v) == 'table' and SPRAAK_PRIO[v.language] or nil
			local fra = kvalTid(s, 'P580')
			local til = kvalTid(s, 'P582')
			if prio and til then
				-- Bruk fullt intervall fra tidTilIntervall (dekker f.Kr., måned- og årspresisjon)
				local tilTall = til.hi or (til.aarsPresisjon and (til.aar * 10000 + 1231) or til.tall)
				local fraTall = fra and (fra.lo or (fra.aarsPresisjon and (fra.aar * 10000 + 101) or fra.tall)) or -math.huge

				local dekkerHele = (fraTall <= lo and hi <= tilTall)
				local overlapperDelvis = (not dekkerHele) and (fraTall <= hi and lo <= tilTall)

				if overlapperDelvis then
					tvetydig = true
				elseif dekkerHele then
					local kand = {
						tekst = v.text,
						prio = prio,
						fra = fraTall,
						pref = (s.rank == 'preferred'),
					}
					if not beste
						or (kand.pref and not beste.pref)
						or (kand.pref == beste.pref and kand.fra > beste.fra)
						or (kand.pref == beste.pref and kand.fra == beste.fra and kand.prio < beste.prio) then
						beste = kand
					end
				end
			end
		end
	end

	if tvetydig then
		return nil, true
	end
	return beste and beste.tekst or nil, false
end

return p
