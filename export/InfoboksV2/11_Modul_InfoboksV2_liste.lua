-- Modul:InfoboksV2/liste
-- Viser flere verdier i samme felt. Vi sorterer listen og kan fjerne gjentakelser.
-- Med vis = 5 ser leseren de fem første oppføringene og kan åpne resten av listen.
local i18n = mw.loadJsonData('Modul:WikidataKjerne/data/i18n.json')

local p = {}

--- Lager en HTML-liste, eller gir nil hvis listen er tom. Bare oppføringene som
-- er synlige fra starten, får fotnoter.
-- @param verdier table { { tekst=, noekkel=, dato=, foretrukket=, utsagn= }, ... }
-- @param opt table { unik=bool, sorter='nyeste'|'eldste'|nil, foretrukketForst=bool, vis=number, refFunksjon=fn, kildeScoreFn=fn }
function p.bygg(verdier, opt)
	if not verdier or #verdier == 0 then
		return nil
	end
	opt = opt or {}

	-- Kopier for å unngå å mutere input
	local arbeids = {}
	for i, v in ipairs(verdier) do
		table.insert(arbeids, {
			tekst = v.tekst,
			noekkel = v.noekkel or v.tekst,
			dato = v.dato or '',
			foretrukket = v.foretrukket and true or false,
			kildeScore = v.kildeScore,
			utsagn = v.utsagn,
			idx = i,
		})
	end

	-- 1. Sorter preferred først, deretter kronologisk med daterte oppføringer alltid foran udaterte
	if opt.foretrukketForst or opt.sorter then
		table.sort(arbeids, function(a, b)
			if opt.foretrukketForst and a.foretrukket ~= b.foretrukket then
				return a.foretrukket
			end
			if opt.sorter == 'nyeste' or opt.sorter == 'eldste' then
				local aHar = (a.dato ~= '')
				local bHar = (b.dato ~= '')
				if aHar ~= bHar then
					return aHar
				end
				if aHar and a.dato ~= b.dato then
					if opt.sorter == 'nyeste' then
						return a.dato > b.dato
					else
						return a.dato < b.dato
					end
				end
			end
			return a.idx < b.idx
		end)
	end

	-- 2. Dedupliser etter nøkkel; kall kildeScoreFn kun ved faktisk nøkkel-kollisjon
	local function hentScore(item)
		if item.kildeScore ~= nil then
			return item.kildeScore
		end
		if opt.kildeScoreFn and item.utsagn then
			item.kildeScore = opt.kildeScoreFn(item.utsagn) or false
			return item.kildeScore
		end
		item.kildeScore = false
		return false
	end

	local function visningsNoekkel(tekst)
		if not tekst or tekst == '' then return '' end
		local t = tostring(tekst)
		t = t:gsub('<[^>]+>', '')
		t = t:gsub('%[%[[^|%]]+|([^%]]+)%]%]', '%1'):gsub('[%[%]]', '')
		t = t:gsub('%s+', ' ')
		return mw.ustring.lower(mw.text.trim(t))
	end

	local function harWikilenke(tekst)
		return tostring(tekst or ''):find('%[%[') ~= nil
	end

	if opt.unik ~= false then
		local settNoekkel, settVisning, ut = {}, {}, {}
		for _, v in ipairs(arbeids) do
			local vVis = visningsNoekkel(v.tekst)
			local eksIdx = settNoekkel[v.noekkel]
			if not eksIdx and vVis ~= '' and settVisning[vVis] then
				-- Lik visningstekst slås bare sammen når nøyaktig én av dem har artikkellenke
				-- (typisk duplikat-element uten sitelink). To lenker til ulike artikler, eller to
				-- ulenkede verdier med samme navn (f.eks. to barn som heter «Ola Hansen»), er ulike ting.
				local kandIdx = settVisning[vVis]
				if harWikilenke(ut[kandIdx].tekst) ~= harWikilenke(v.tekst) then
					eksIdx = kandIdx
				end
			end
			if not eksIdx then
				table.insert(ut, v)
				local nyIdx = #ut
				settNoekkel[v.noekkel] = nyIdx
				if vVis ~= '' then
					settVisning[vVis] = nyIdx
				end
			else
				local eks = ut[eksIdx]
				if not opt.foretrukketForst or v.foretrukket == eks.foretrukket then
					local vHarLenke = harWikilenke(v.tekst)
					local eksHarLenke = harWikilenke(eks.tekst)
					local skalErstatte = false
					if vHarLenke ~= eksHarLenke then
						skalErstatte = vHarLenke
					else
						local vSc = hentScore(v)
						local eksSc = hentScore(eks)
						local vHar = type(vSc) == 'number'
						local eksHar = type(eksSc) == 'number'
						skalErstatte = (vHar and not eksHar) or (vHar and eksHar and vSc < eksSc)
					end
					if skalErstatte then
						ut[eksIdx] = v
						settNoekkel[v.noekkel] = eksIdx
						if vVis ~= '' then
							settVisning[vVis] = eksIdx
						end
					end
				end
			end
		end
		arbeids = ut
	end

	if #arbeids == 0 then
		return nil
	end

	local function medRef(item)
		local refStr = (opt.refFunksjon and item.utsagn) and (opt.refFunksjon(item.utsagn) or '') or ''
		return item.tekst .. refStr
	end

	-- Enkeltverdi returneres rent uten <ul>-innpakning
	if #arbeids == 1 and not opt.alltidListe then
		return medRef(arbeids[1])
	end

	-- 3. Vis de første oppføringene med fotnoter. Resten vises først når leseren åpner listen.
	local grense = opt.vis or #arbeids
	local antallSynlige = math.min(grense, #arbeids)

	local liste = mw.html.create('ul'):addClass('ib-liste plainlist')
	for i = 1, antallSynlige do
		liste:tag('li'):wikitext(medRef(arbeids[i]))
	end

	if #arbeids > grense then
		local antallSkjult = #arbeids - grense
		local utvidTekst = (i18n.liste.visMer:gsub('%$1', function() return tostring(antallSkjult) end))
		local rest = mw.html.create('div')
			:addClass('mw-collapsible mw-collapsed ib-mer')
			:attr('data-expandtext', utvidTekst)
			:attr('data-collapsetext', i18n.liste.visFaerre)
		local ul = rest:tag('ul'):addClass('ib-liste plainlist mw-collapsible-content')
		for i = grense + 1, #arbeids do
			-- Bevisst uten refFunksjon: skjulte overflow-elementer skal ikke oversvømme == Referanser ==
			ul:tag('li'):wikitext(arbeids[i].tekst)
		end
		return tostring(liste) .. tostring(rest)
	end

	return tostring(liste)
end

return p
