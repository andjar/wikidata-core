-- Modul:WikidataKjerne/kategori
-- Finner kategorier for blant annet personer, arter og steder. Når en regel er
-- slått av i i18n.json, hopper vi over oppslagene som hører til den.
local kjerne = require('Modul:WikidataKjerne')
local utvalg = require('Modul:WikidataKjerne/utvalg')
local i18n = mw.loadJsonData('Modul:WikidataKjerne/data/i18n.json')

local p = {}

local function somListe(v)
	if v == nil then return {} end
	if type(v) == 'table' then return v end
	return { v }
end

local function settFraListe(liste)
	local s = {}
	for _, v in ipairs(liste or {}) do
		s[v] = true
	end
	return s
end

local function trekkUtQid(snak)
	local sv = snak and kjerne.lesSnakVerdi(snak)
	if sv and sv.snaktype == 'value' and type(sv.verdi) == 'table' and sv.verdi.id then
		return sv.verdi.id
	end
	return nil
end

--- Sjekker om regelen er slått på i innstillingene. Regler uten navn er alltid aktive.
function p.erRegelAktiv(regelNavn, policyOverstyring)
	if not regelNavn or regelNavn == '' then
		return true
	end
	if type(policyOverstyring) == 'table' and policyOverstyring[regelNavn] ~= nil then
		return policyOverstyring[regelNavn] == true
	end
	return (i18n.automatiskeKategorier and i18n.automatiskeKategorier[regelNavn] == true) or false
end

--- Vedlikeholdskategorier sier noe om hvordan malen er brukt eller om tilstanden til dataene
-- (ukjente parametre, feil på datasider, gamle tall, lokale verdier som avviker fra Wikidata),
-- ikke om emnet. Alle slås av og på samlet med regelen «vedlikehold» i i18n.json.
function p.vedlikeholdAktiv(policyOverstyring)
	return p.erRegelAktiv('vedlikehold', policyOverstyring)
end

--- Finner kategorinavn uten «Kategori:» for et element, for eksempel et lærested.
function p.fraMalElement(maalQid, spec)
	if not maalQid or maalQid == '' or not spec then
		return {}
	end
	if spec.bareFor then
		local tillatt = settFraListe(somListe(spec.bareFor))
		if not tillatt[maalQid] then
			return {}
		end
	end
	if spec.kart and spec.kart[maalQid] then
		return { (tostring(spec.kart[maalQid]):gsub('^Kategori:', '')) }
	end

	local ut = {}
	local sett = {}
	local function leggTil(katNavn)
		if not katNavn or katNavn == '' then return end
		local ren = (tostring(katNavn):gsub('^Kategori:', ''))
		if ren ~= '' and not sett[ren] then
			sett[ren] = true
			table.insert(ut, ren)
		end
	end

	if spec.kategoriEgenskap then
		local katPider = somListe(spec.kategoriEgenskap)
		local maksDybde = spec.oppover and (spec.maksDybde or 5) or 0
		local stoppVedForste = (spec.stoppVedForste ~= false)
		local frontier = { maalQid }
		local besokt = {}

		for dybde = 0, maksDybde do
			if #frontier == 0 then break end
			local neste = {}
			for _, cur in ipairs(frontier) do
				if not besokt[cur] then
					besokt[cur] = true
					for _, kpid in ipairs(katPider) do
						for _, st in ipairs(kjerne.hentBesteUtsagn(cur, kpid)) do
							local katQid = trekkUtQid(st.mainsnak)
							if katQid then
								local sl = kjerne.hentSitelink(katQid)
								if sl and sl:find('^Kategori:') then
									leggTil(sl)
								end
							end
						end
					end
					if dybde < maksDybde and spec.oppover then
						for _, oppSt in ipairs(kjerne.hentBesteUtsagn(cur, spec.oppover)) do
							local oppQid = trekkUtQid(oppSt.mainsnak)
							if oppQid and not besokt[oppQid] then
								table.insert(neste, oppQid)
							end
						end
					end
				end
			end
			if #ut > 0 and stoppVedForste then
				return ut
			end
			frontier = neste
		end
	end

	if #ut == 0 and spec.mal then
		local lbl = kjerne.hentEtikettRen(maalQid)
		if lbl and lbl ~= '' then
			leggTil(kjerne.formaterMal(spec.mal, lbl))
		end
	end

	return ut
end

--- Finner kategorier ut fra utsagn vi allerede har hentet.
function p.losFraUtsagn(utsagnListe, spec, policyOverstyring)
	if not spec or not p.erRegelAktiv(spec.regel, policyOverstyring) then
		return {}
	end
	local qider = {}
	local settQ = {}
	for _, s in ipairs(utsagnListe or {}) do
		if spec.kvalifikator then
			local ql = kjerne.kvalifikatorer(s, spec.kvalifikator)
			for _, sn in ipairs(ql) do
				local q = trekkUtQid(sn)
				if q and not settQ[q] then
					settQ[q] = true
					table.insert(qider, q)
				end
			end
		else
			local q = trekkUtQid(s.mainsnak)
			if q and not settQ[q] then
				settQ[q] = true
				table.insert(qider, q)
			end
		end
	end

	local ut = {}
	local settKat = {}
	for _, q in ipairs(qider) do
		for _, k in ipairs(p.fraMalElement(q, spec)) do
			if not settKat[k] then
				settKat[k] = true
				table.insert(ut, k)
			end
		end
	end
	return ut
end

--- Henter utsagnene som regelen gjelder, og finner kategoriene for elementet.
function p.losRegel(qid, spec, policyOverstyring)
	if not kjerne.erGyldigId(qid) or not spec or not spec.property or not p.erRegelAktiv(spec.regel, policyOverstyring) then
		return {}
	end
	local grupper = utvalg.utvalg(qid, {
		property = spec.property,
		hvor = spec.hvor,
		velg = spec.velg or 'alle',
		kilde = spec.kilde,
	})
	local flate = {}
	for _, gr in ipairs(grupper) do
		for _, s in ipairs(gr.utsagn or {}) do
			table.insert(flate, s)
		end
	end
	return p.losFraUtsagn(flate, spec, policyOverstyring)
end

--- Frittstående inngang for Mal:Taksoboks: {{#invoke:WikidataKjerne/kategori|takson|qid={{{qid|}}}}}
function p.takson(frame, policyOverstyring)
	local titleObj = mw.title.getCurrentTitle()
	if not titleObj or titleObj.namespace ~= 0 then
		return ''
	end
	local argQid = frame and frame.args and frame.args.qid and mw.text.trim(tostring(frame.args.qid)) or ''
	local sidensQid = kjerne.sideElement()
	if argQid ~= '' and sidensQid and argQid ~= sidensQid then
		return ''
	end
	local qid = (argQid ~= '' and argQid) or sidensQid
	if not kjerne.erGyldigId(qid) then
		return ''
	end
	local katter = p.losRegel(qid, {
		regel = 'takson',
		property = 'P171',
		kategoriEgenskap = 'P910',
		oppover = 'P171',
		maksDybde = 5,
		stoppVedForste = true,
	}, policyOverstyring)
	local ut = {}
	for _, k in ipairs(katter) do
		table.insert(ut, '[[Kategori:' .. k .. ']]')
	end
	return table.concat(ut)
end

return p
