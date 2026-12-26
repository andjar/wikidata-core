-- Modul:Wikidatalenker
-- Genererer grupperte eksterne lenker fra autoritative identifikatorer på Wikidata
-- (SNL, NBL, NKL, Stortinget, Historisk befolkningsregister, Kulturminnesøk, IMDb, Olympedia m.fl.).
-- Gjenbruker Modul:WikidataKjerne/kilde for P1630-lenkemaler og URL-sikkerhet.
local kjerne = require('Modul:WikidataKjerne')
local def = require('Modul:WikidataKjerne/definisjon')
local kilde = require('Modul:WikidataKjerne/kilde')
local snak = require('Modul:WikidataKjerne/snak')
local data = mw.loadJsonData('Modul:Wikidatalenker/data.json')

local p = {}

local function splittSett(tekst)
	local sett, finnes = {}, false
	for del in (tekst or ''):gmatch('[^,%s]+') do
		sett[del] = true
		finnes = true
	end
	return sett, finnes
end

local function byggUrl(pid, verdi, reserveMal)
	local meta = kilde.hentEgenskapMetadata(pid)
	local mal = (meta and meta.urlMal) or reserveMal
	if not mal or not mal:find('%$1') then return nil end
	local kodet = kilde.urlEncodeId and kilde.urlEncodeId(verdi) or verdi
	local url = mal:gsub('%$1', function() return kodet end)
	if not kilde.erGyldigHttpUrl(url) then return nil end
	return kjerne.tryggUrl(url)
end

local function hentVerdi(qid, pid, krevKilde)
	for _, st in ipairs(kjerne.hentBesteUtsagn(qid, pid)) do
		if not krevKilde or kilde.harGyldigKilde(st) then
			local v = snak.verdi(st.mainsnak)
			if type(v) == 'string' and mw.text.trim(v) ~= '' then
				return mw.text.trim(v)
			end
		end
	end
	return nil
end

--- Viser grupperte eksterne lenker fra Wikidata.
function p.vis(frame)
	local args = def.lesArgumenter(frame)
	local qid = args.qid or kjerne.sideElement()
	if not kjerne.erGyldigId(qid) then return '' end

	local gruppeFilter, harGruppeFilter = splittSett(args.grupper)
	local kunFilter, harKunFilter = splittSett(args.kun)
	local utelat = splittSett(args.utelat)
	local visNettsted = (args.nettsted ~= 'nei')
	local krevKilde = (args.kun_kildebelagt == 'ja')
	local visOverskrift = (args.overskrift == 'ja')

	local visNavn = kjerne.rensTekst(kjerne.hentEtikettRen(qid) or mw.title.getCurrentTitle().text or qid)
	local ut = {}

	if visNettsted and not utelat.P856 and (not harKunFilter or kunFilter.P856) then
		local nettstedUrl = hentVerdi(qid, 'P856', krevKilde)
		if nettstedUrl and kilde.erGyldigHttpUrl(nettstedUrl) then
			local trygg = kjerne.tryggUrl(nettstedUrl)
			if trygg then
				table.insert(ut, '* [' .. trygg .. ' Offisielt nettsted]')
			end
		end
	end

	for _, gruppe in ipairs(data.grupper or {}) do
		if not harGruppeFilter or gruppeFilter[gruppe.id] then
			local linjer = {}
			for _, post in ipairs(gruppe.poster or {}) do
				local pid = post.pid
				if not utelat[pid] and (not harKunFilter or kunFilter[pid]) then
					local idVerdi = hentVerdi(qid, pid, krevKilde)
					if idVerdi then
						local url = byggUrl(pid, idVerdi, post.urlMal)
						if url then
							local kildeNavn = kjerne.rensTekst(post.navn or pid)
							table.insert(linjer, '* [' .. url .. ' ' .. visNavn .. '] – ' .. kildeNavn)
						end
					end
				end
			end
			if #linjer > 0 then
				if visOverskrift then
					table.insert(ut, ';' .. kjerne.rensTekst(gruppe.tittel or gruppe.id))
				end
				for _, l in ipairs(linjer) do table.insert(ut, l) end
			end
		end
	end

	return table.concat(ut, '\n')
end

return p
