-- Oppslag i Wikibase. Flere felt kan bruke samme svar mens MediaWiki bygger siden.
local p = {}
--- Gir ID-en til elementet som er knyttet til siden, eller nil hvis siden mangler et element.
function p.sideElement() return mw.wikibase.getEntityIdForCurrentPage() end
--- Henter den korte beskrivelsen fra Wikidata.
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
local tittelCache = {}

--- Sjekker om ID-en har gyldig form. Det kan likevel hende at elementet mangler.
function p.erGyldigId(id)
	if type(id) ~= 'string' or id == '' then return false end
	if mw and mw.wikibase and mw.wikibase.isValidEntityId then
		return mw.wikibase.isValidEntityId(id)
	end
	return id:match('^[QP][1-9]%d*$') ~= nil
end

--- Tømmer lagrede svar mellom tester som kjører i samme Lua-miljø.
function p.nullstillCache()
	besteCache = {}
	alleCache = {}
	etikettCache = {}
	lenkeCache = {}
	instansCache = {}
	spraakEtikettCache = {}
	foreldetCache = {}
	tittelCache = {}
end

--- Gir ID-en til elementet som er knyttet til en gitt sidetittel på denne wikien, eller nil.
function p.elementForTittel(tittel)
	if type(tittel) ~= 'string' or tittel == '' then return nil end
	if tittelCache[tittel] == nil then
		local id = mw.wikibase.getEntityIdForTitle and mw.wikibase.getEntityIdForTitle(tittel)
		tittelCache[tittel] = id or false
	end
	return tittelCache[tittel] or nil
end

--- Henter alle utsagn med foretrukket rang for egenskapen. Hvis ingen har denne
-- rangen, får du alle utsagn med normal rang. En tom liste betyr at ingen passer.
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

--- Henter både foretrukne og normale utsagn, for eksempel når du trenger eldre folketall.
-- Med opt.medForeldet = true får du også utsagn med foreldet rang. Bruk dette bare
-- til feilsøking eller oppslag av tekniske koder, for eksempel landkoder til flagg.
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

--- Gir etiketten og språkkoden som to verdier. Hvis etiketten mangler også på
-- reservespråkene, er begge nil. Teksten kan inneholde tegn som må kodes før visning.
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

--- Gir etiketten som ren tekst, for eksempel til sortering.
function p.hentEtikettRen(qid)
	local tekst = p.hentEtikettMedSpraak(qid)
	return tekst
end

--- Henter etiketten på det angitte språket. Gir nil hvis den mangler på dette språket.
function p.hentEtikettPaaSpraak(qid, spraak)
	if not p.erGyldigId(qid) or not spraak then return nil end
	local k = qid .. ':' .. spraak
	if spraakEtikettCache[k] == nil then
		spraakEtikettCache[k] = mw.wikibase.getLabelByLang(qid, spraak) or false
	end
	return spraakEtikettCache[k] or nil
end

--- Gir sidetittelen på denne wikien, eller nil hvis elementet ikke er knyttet til noen side her.
function p.hentSitelink(qid)
	if not p.erGyldigId(qid) then return nil end
	if lenkeCache[qid] == nil then
		lenkeCache[qid] = mw.wikibase.getSitelink(qid) or false
	end
	return lenkeCache[qid] or nil
end

--- Sjekker om P31 viser til en av klassene i maalKlasser. Et treff gir klassens ID og false.
-- Uten treff får du false, false. Hvis Wikibase nådde grensen for oppslag, får du
-- false, true. Da vet vi fortsatt ikke om elementet tilhører klassen.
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
