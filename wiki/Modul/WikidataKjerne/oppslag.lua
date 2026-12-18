-- Smale Wikibase-kall. Ingen avhengighet til utvalg, kilder eller visning.
local p = {}
function p.sideElement() return mw.wikibase.getEntityIdForCurrentPage() end
function p.beskrivelse(id)
	if p.erGyldigId(id) then return mw.wikibase.getDescription(id) end
end

local besteCache = {}
local alleCache = {}
local etikettCache = {}
local lenkeCache = {}
local instansCache = {}
local spraakEtikettCache = {}
local foreldetCache = {}

--- Sjekker om en streng er en gyldig Wikibase entitets-ID (Q... eller P...).
function p.erGyldigId(id)
	if type(id) ~= 'string' or id == '' then return false end
	if mw and mw.wikibase and mw.wikibase.isValidEntityId then
		return mw.wikibase.isValidEntityId(id)
	end
	return id:match('^[QP][1-9]%d*$') ~= nil
end

--- Nullstiller per-parse cacher (nyttig for enhetstester som gjenbruker samme Lua-instans).
function p.nullstillCache()
	besteCache = {}
	alleCache = {}
	etikettCache = {}
	lenkeCache = {}
	instansCache = {}
	spraakEtikettCache = {}
	foreldetCache = {}
end

--- Henter beste utsagn (C.Px) med per-parse memoisering.
function p.hentBesteUtsagn(qid, pid)
	if not p.erGyldigId(qid) or not p.erGyldigId(pid) or not pid:match('^P[1-9]%d*$') then
		return {}
	end
	local k = qid .. ':' .. pid
	if not besteCache[k] then
		besteCache[k] = mw.wikibase.getBestStatements(qid, pid) or {}
	end
	return besteCache[k]
end

--- Henter alle ikke-utdaterte (ikke-deprecated) utsagn (C.Px) med per-parse memoisering.
-- @param opt table|nil { medForeldet = true } tar også med utsagn med foreldet rang. Bare for oppslag der
--   verdien brukes som teknisk nøkkel (f.eks. landkode til flagg), aldri for opplysninger som vises.
function p.hentAlleUtsagn(qid, pid, opt)
	if not p.erGyldigId(qid) or not p.erGyldigId(pid) or not pid:match('^P[1-9]%d*$') then
		return {}
	end
	local k = qid .. ':' .. pid
	if opt and opt.medForeldet then
		if not foreldetCache[k] then
			foreldetCache[k] = mw.wikibase.getAllStatements(qid, pid) or {}
		end
		return foreldetCache[k]
	end
	if not alleCache[k] then
		local alle = mw.wikibase.getAllStatements(qid, pid) or {}
		local filtrert = {}
		for _, s in ipairs(alle) do
			if s.rank ~= 'deprecated' then
				table.insert(filtrert, s)
			end
		end
		alleCache[k] = filtrert
	end
	return alleCache[k]
end

--- Henter ren etikett + språkkode via getLabelWithLang (L.xx) med memoisering.
function p.hentEtikettMedSpraak(qid)
	if not p.erGyldigId(qid) then
		return nil, nil
	end
	if not etikettCache[qid] then
		local tekst, spraak = mw.wikibase.getLabelWithLang(qid)
		etikettCache[qid] = { tekst = tekst or false, spraak = spraak or false }
	end
	local c = etikettCache[qid]
	return c.tekst or nil, c.spraak or nil
end

--- Henter ren etiketttekst (uten HTML lang-span; egnet til sitater og sorteringsnøkler).
function p.hentEtikettRen(qid)
	local tekst = p.hentEtikettMedSpraak(qid)
	return tekst
end

--- Etikett på ett bestemt språk (L.xx), uten reservespråk; nil hvis den mangler.
function p.hentEtikettPaaSpraak(qid, spraak)
	if not p.erGyldigId(qid) or not spraak then return nil end
	local k = qid .. ':' .. spraak
	if spraakEtikettCache[k] == nil then
		spraakEtikettCache[k] = mw.wikibase.getLabelByLang(qid, spraak) or false
	end
	return spraakEtikettCache[k] or nil
end

--- Henter sitelink for nowiki (S) med memoisering.
function p.hentSitelink(qid)
	if not p.erGyldigId(qid) then return nil end
	if lenkeCache[qid] == nil then
		lenkeCache[qid] = mw.wikibase.getSitelink(qid) or false
	end
	return lenkeCache[qid] or nil
end

--- Sjekker P31-klasse med trygg håndtering av 3-veis retur fra getReferencedEntityId:
-- string = treff, nil = ikke treff, false = ressursgrense nådd (fail-open).
function p.sjekkInstansAv(qid, maalKlasser)
	if not p.erGyldigId(qid) then
		return false, false
	end
	local key = qid .. ':' .. table.concat(maalKlasser, ',')
	if instansCache[key] == nil then
		local res = mw.wikibase.getReferencedEntityId(qid, 'P31', maalKlasser)
		if res == false then
			instansCache[key] = { treff = false, uavklart = true }
		elseif type(res) == 'string' then
			instansCache[key] = { treff = res, uavklart = false }
		else
			instansCache[key] = { treff = false, uavklart = false }
		end
	end
	local c = instansCache[key]
	return c.treff, c.uavklart
end

return p
