-- Modul:Tabell/motor
-- Hver tabell har en definisjon i Modul:Tabell/<navn>. Den angir hvilke utsagn
-- som skal bli rader, og hvor hver kolonne henter opplysningene fra.
-- I en resultatliste kan for eksempel deltakeren være hovedverdien, mens
-- plassering og tid er kvalifikatorer på det samme utsagnet.
--
-- Modulene i WikidataKjerne leser definisjonen, velger og sorterer utsagnene,
-- formaterer verdiene og lager fotnoter. Funksjoner for et bestemt fagområde,
-- for eksempel medaljer i idrett, ligger i Modul:Tabell/format/<navn>.
--
-- Bruk: {{#invoke:Tabell/motor|vis|<definisjon>}}           (element: sidens eget)
--       {{#invoke:Tabell/motor|vis|<definisjon>|qid=Q123}}  (eller første posisjonsparameter i malkallet)
--       {{#invoke:Tabell/motor|dok|<definisjon>}}           (dokumentasjon og feilkontroll for en definisjon)
-- Malparametre for alle tabeller: qid=, tittel=nei (skjul tabelltittel), rediger=nei (skjul ✎-lenker).
--
-- Definisjon (alle nøkler unntatt kolonner er valgfrie):
--   beskrivelse = 'Tekst til /dok'
--   arver       = 'annen_definisjon'       -- slås sammen; nøklene her vinner, lister erstattes
--   formater    = 'sport'                  -- domenemodul Modul:Tabell/format/sport: formatere, og ev.
--                                          -- radkilder og behandlere (se under)
--   parametre   = { element = 'kommune' }  -- malparameter som gir elementet (i tillegg til qid=)
--   rader       = { egenskap = 'P710', hvor = { … }, rang = 'beste', kilde = '…', behandle = '…' }
--       hvor:     som i infoboksene, og `verdi = { 'Q…' }` for krav til hovedverdien
--       kilde:    radkilde i domenemodulen: function(ctx) -> { elementer = { 'Q…', … }, hvor = { … } }
--                 eller nil, feilmelding. Utsagnene hentes da fra disse elementene i stedet for sidens.
--       behandle: behandler i domenemodulen: function(rader, ctx) -> rader. Kan slå sammen rader, legge
--                 inn merknadsrader ({ merknad = 'tekst' }), sette rad.felt.<navn> (tekst eller
--                 { tekst, css }) og rad.css, og kalle ctx.kategori(navn) / ctx.fotnote(tekst).
--   deltabeller = { egenskap = 'P527', klasse = 'Q599999', tittel = "'''$1'''" }
--                                          -- én tabell per del av elementet (P31-filter valgfritt)
--   sorter      = 'plass' | { kolonne = 'plass', synkende = true, tall = false } | { kvalifikator = 'P580' }
--                                          -- etter en kolonnes (eller en egen) kvalifikator; tall stigende,
--                                          -- tomme sist
--   tabell      = { klasse = 'wikitable sortable', css = { … }, overskrifter = false }
--   tittel      = 'Tekst med $1' | { tekst = '… $1', format = 'formater' }
--                                          -- tabelltittel (caption); $1 = elementet, formatert
--   fotnote     = 'Kilde: [[d:$1|Wikidata]].'  -- under tabellen; $1 = elementets Q-ID
--   radstil     = { format = 'medaljefarge', kolonne = 'plass' }   -- formaterer gir bakgrunnsfarge
--   tom         = 'Tekst når det ikke finnes rader'
--   kolonner    = { kolonne, … }
-- Kolonne:
--   id, overskrift, justering = 'venstre'|'midt', css = { … }
--   verdi    = { hoved = true } | { kvalifikator = 'P1352' | { 'P2043', 'P2781' } } | { element = true }
--              | { felt = 'navn' }   (verdi satt av en behandler)
--              med egenskap = 'P569': slå opp egenskapen på elementet verdien peker på (eller på radens
--              element), f.eks. { element = true, egenskap = 'P18' } eller { hoved = true, egenskap = 'P17' }
--              velg = 'første' (standard) | 'alle' (sammen med skille) | 'første treff' | 'eneste'
--   format   = navn på formater (WikidataKjerne/formater eller domenemodulen); standard 'lenke'
--   desimaler, skille, storrelse            -- sendes til formateren / mellom flere verdier / bildestørrelse
--   reserve  = { verdi = …, format = …, tekst = '–' }   -- når verdi er tom (tekst overstyrer resultatet)
--   tillegg  = { verdi = …, format = …, mellom = '<br>' } -- legges etter verdien (standard mellomrom)
--   rediger  = true                        -- ✎-lenke til Wikidata-elementet verdien gjelder
--   kilder   = true | { maks = 2 }         -- Wikidata-kilder for radens utsagn
--   fet      = true                        -- uthev verdien (ikke reserve)
--   tom      = '–'                         -- tekst i tom celle
--   skjulTom = true                        -- utelat kolonnen når ingen rader har verdi i den
--   dynamisk = { deler = { egenskap = 'P527', etikett = 'Attempt #(%d+)' | klasse = 'Q…' },
--                rader = 'P710', overskrift = '$1' }
--              -- én kolonne per del; cellen hentes fra utsagnet i delen med samme hovedverdi som raden

local p = {}

local kjerne = require('Modul:WikidataKjerne')
local kilde = require('Modul:WikidataKjerne/kilde')
local utvalg = require('Modul:WikidataKjerne/utvalg')
local formater = require('Modul:WikidataKjerne/formater')
local definisjon = require('Modul:WikidataKjerne/definisjon')
local samling = require('Modul:WikidataKjerne/samling')
local tidsutvalg = require('Modul:WikidataKjerne/tidsutvalg')

-- Skjema --------------------------------------------------------------------------------------------

local PIDER = { liste = 'string', eller = 'string' }
local VERDI = {
	felt = {
		hoved = 'boolean', kvalifikator = PIDER, element = 'boolean', felt = 'string', egenskap = 'string',
		wikidata = 'table',
		velg = { verdier = { 'første', 'alle', 'første treff', 'eneste' } },
	},
}
local DELSPEC = {
	felt = {
		verdi = VERDI, format = 'string', tekst = 'string', desimaler = 'number', skille = 'string',
		mellom = 'string', storrelse = 'string',
	},
}
local KOLONNE = {
	felt = {
		id = 'string', overskrift = 'string', justering = { verdier = { 'venstre', 'midt' } }, css = 'table',
		klasse = 'string',
		verdi = VERDI, format = 'string', desimaler = 'number', skille = 'string', storrelse = 'string',
		reserve = DELSPEC, tillegg = DELSPEC,
		kilder = { felt = { maks = 'number' }, eller = 'boolean' },
		merknader = 'boolean',
		fet = 'boolean', tom = 'string', rediger = 'boolean', skjulTom = 'boolean',
		dynamisk = {
			felt = {
				deler = { felt = { egenskap = 'string', etikett = 'string', klasse = 'string' } },
				rader = 'string', overskrift = 'string',
			},
		},
	},
}
local SKJEMA = {
	felt = {
		beskrivelse = 'string', arver = 'string', formater = 'string', tom = 'string', feilElement = 'string',
		parametre = { felt = { element = 'string' } },
		rader = {
			felt = {
				egenskap = 'string', hvor = 'table', rang = { verdier = { 'beste', 'alle' } },
				kilde = 'string', behandle = 'string', utenKvalifikator = 'string',
				tidsregel = 'string', radtype = { verdier = { 'utsagn', 'element' } }, velg = { verdier = { 'alle', 'beste' } },
				aapenSlutt = 'boolean', tidValgfri = 'boolean',
				vervEgenskap = 'string', standardDataside = 'string', enhetsformat = 'string', antaSlutt = 'boolean',
			},
		},
		deltabeller = { felt = { egenskap = 'string', klasse = 'string', tittel = 'string' } },
		sorter = { felt = { kolonne = 'string', kvalifikator = PIDER, synkende = 'boolean', tall = 'boolean' }, eller = 'string' },
		tabell = { felt = { klasse = 'string', css = 'table', overskrifter = 'boolean' } },
		tittel = { felt = { tekst = 'string', format = 'string' }, eller = 'string' },
		fotnote = 'string',
		radstil = { felt = { format = 'string', kolonne = 'string' } },
		kolonner = { liste = KOLONNE },
	},
}
p.SKJEMA = SKJEMA

local function finnKolonne(kolonner, id)
	for _, k in ipairs(kolonner or {}) do
		if k.id == id then return k end
	end
	return nil
end

local function domeneFunksjon(domene, gruppe, navn)
	local g = domene and domene[gruppe]
	local f = type(g) == 'table' and g[navn] or nil
	return type(f) == 'function' and f or nil
end

--- Sjekk at kolonnene og funksjonene som definisjonen viser til, finnes.
local function kontrollerInnhold(def, domene, navn)
	local problemer = {}
	local function feil(t) table.insert(problemer, navn .. ': ' .. t) end
	local function sjekkFormat(fmt, hvor)
		if fmt and not formater.finn(fmt, domene) then
			feil(hvor .. ': ukjent format «' .. fmt .. '»')
		end
	end
	if not def.kolonner or #def.kolonner == 0 then feil('mangler kolonner') end
	for i, k in ipairs(def.kolonner or {}) do
		local hvor = 'kolonner[' .. i .. ']' .. (k.id and (' (' .. k.id .. ')') or '')
		sjekkFormat(k.format, hvor)
		if k.reserve then sjekkFormat(k.reserve.format, hvor .. '.reserve') end
		if k.tillegg then sjekkFormat(k.tillegg.format, hvor .. '.tillegg') end
	end
	if def.radstil then
		sjekkFormat(def.radstil.format, 'radstil')
		if not finnKolonne(def.kolonner, def.radstil.kolonne) then
			feil('radstil: ingen kolonne med id «' .. tostring(def.radstil.kolonne) .. '»')
		end
	end
	if type(def.tittel) == 'table' then sjekkFormat(def.tittel.format, 'tittel') end
	if def.sorter and not (type(def.sorter) == 'table' and def.sorter.kvalifikator) then
		local id = type(def.sorter) == 'table' and def.sorter.kolonne or def.sorter
		local k = finnKolonne(def.kolonner, id)
		if not k then
			feil('sorter: ingen kolonne med id «' .. tostring(id) .. '»')
		elseif not (k.verdi and k.verdi.kvalifikator) then
			feil('sorter: kolonnen «' .. id .. '» henter ingen kvalifikator')
		end
	end
	local rader = def.rader or {}
	if not rader.egenskap then feil('rader.egenskap mangler') end
	if rader.tidsregel and not tidsutvalg.type(rader.tidsregel) then feil('Ukjent tidsregel.') end
	if rader.aapenSlutt and tidsutvalg.type(rader.tidsregel) ~= 'dato' and tidsutvalg.type(rader.tidsregel) ~= 'periode' then
		feil('rader.aapenSlutt krever en tidsregel med start og slutt (på_dato, overlapper eller i_periode)')
	end
	if rader.tidValgfri and not rader.tidsregel then feil('rader.tidValgfri krever en tidsregel') end
	if rader.kilde and not domeneFunksjon(domene, 'radkilder', rader.kilde) then
		feil('rader.kilde: domenemodulen har ingen radkilde «' .. rader.kilde .. '»')
	end
	if rader.behandle and not domeneFunksjon(domene, 'behandlere', rader.behandle) then
		feil('rader.behandle: domenemodulen har ingen behandler «' .. rader.behandle .. '»')
	end
	return problemer
end

--- Leser tabelldefinisjonen, tar med innstillinger den arver og kontrollerer resultatet.
-- Gir definisjonen, modulen for fagområdet og en liste med eventuelle feil.
function p.lastDefinisjon(navn)
	local def, problemer
	if type(navn) == 'table' then
		def, navn = navn, 'oppskrift'
		problemer = definisjon.valider(def, SKJEMA, navn)
	else
		def, problemer = definisjon.last('Modul:Tabell/', navn, { skjema = SKJEMA, motor = 'Modul:Tabell/motor' })
	end
	local domene = def.formater and require('Modul:Tabell/format/' .. def.formater) or nil
	for _, pr in ipairs(kontrollerInnhold(def, domene, navn)) do table.insert(problemer, pr) end
	return def, domene, problemer
end

-- Verdier i en rad ------------------------------------------------------------------------------------
-- En rad er { utsagn = …, element = 'Q…' (elementet utsagnet står på), egenskap = 'P…', felt = { … },
-- css = { … } } eller en merknadsrad { merknad = 'wikitekst' }.

local function elementSnak(qid)
	return { snaktype = 'value', datavalue = { type = 'wikibase-entityid', value = { id = qid } } }
end

--- Finn verdiene til en celle. Ta vare på utsagnet og elementet hver verdi kommer fra.
-- @return { { snak, utsagn, element }, … }
local function verdierFor(verdi, rad, krev)
	if not verdi or not rad then return {} end
	local ut = {}
	local u = rad.utsagn
	if verdi.element then
		if rad.element then table.insert(ut, { snak = elementSnak(rad.element), element = rad.element }) end
	elseif verdi.hoved then
		if u and u.mainsnak then table.insert(ut, { snak = u.mainsnak, utsagn = u, element = rad.element }) end
	elseif verdi.kvalifikator then
		for _, sn in ipairs(kjerne.kvalifikatorer(u, verdi.kvalifikator)) do
			table.insert(ut, { snak = sn, utsagn = u, element = rad.element })
		end
	end
	local spec = verdi.wikidata
	if not spec and verdi.egenskap then
		spec = { property = verdi.egenskap, rang = 'beste', velg = verdi.velg == 'alle' and 'alle' or 'beste' }
	end
	if not spec then return ut end
	if krev and spec.kilde ~= 'krev' then
		spec = mw.clone(spec)
		spec.kilde = 'krev'
	end
	local oppslag = {}
	for _, v in ipairs(ut) do
		local maal = kjerne.snakId(v.snak)
		if maal then
			for _, treff in ipairs(utvalg.treff({ element = maal }, spec)) do
				table.insert(oppslag, { snak = treff.utsagn.mainsnak, utsagn = treff.utsagn, element = maal })
			end
		end
	end
	return oppslag
end

--- Viser verdien i det formatet kolonnen angir. Brukes også for tillegg og reserveverdier.
-- @return tekst|nil, første snak|nil, sortering|nil, css|nil
local function formaterDel(spec, rad, ctx)
	local verdi = spec.verdi
	if verdi and verdi.felt then
		local f = rad.felt and rad.felt[verdi.felt]
		if type(f) == 'table' then return f.tekst, nil, f.sortering, f.css end
		return f, nil, nil, nil
	end
	local verdier = verdierFor(verdi, rad, ctx.krevKilde)
	if #verdier == 0 then return nil end
	local velg = verdi.velg or 'første'
	if velg == 'eneste' and #verdier ~= 1 then return nil end
	local deler, sortering, css = {}, nil, nil
	for i, v in ipairs(verdier) do
		if (velg == 'første' or velg == 'eneste') and i > 1 then break end
		local r = formater.formaterSnak(v.snak, spec.format, {
			utsagn = v.utsagn, element = v.element, frame = ctx.frame, formatere = ctx.domene, krevKilde = ctx.krevKilde,
			desimaler = spec.desimaler, storrelse = spec.storrelse, datoLenke = false,
		})
		if r then
			local tekst = r.tekst
			if verdi.wikidata and verdi.wikidata.kilde ~= 'skjul' and v.utsagn then
				tekst = tekst .. (kilde.lagRefTagger(ctx.frame, v.utsagn, {
					qid = v.element, pid = verdi.wikidata.property, kontekst = ctx.kildeKontekst,
				}) or '')
			end
			table.insert(deler, tekst)
			sortering = sortering or r.sortering
			css = css or r.css
			if velg == 'første treff' then break end
		end
	end
	if #deler == 0 then return nil, verdier[1].snak end
	return table.concat(deler, spec.skille or ', '), verdier[1].snak, sortering, css
end

local function redigeringsmaal(kol, rad)
	local v = kol.verdi or {}
	if v.element or not v.hoved then return rad.element end
	return kjerne.snakId(rad.utsagn and rad.utsagn.mainsnak) or rad.element
end

--- Lager innholdet i én celle. Returnerer wikitekst, sorteringsnøkkel, css.
local function lagCelle(kol, rad, ctx)
	local tekst, snak, sortering, css
	if kol.verdi and (rad.utsagn or rad.element or rad.felt) then
		tekst, snak, sortering, css = formaterDel(kol, rad, ctx)
		if tekst and kol.fet and snak and snak.snaktype == 'value' then
			tekst = "'''" .. tekst .. "'''"
		end
	end
	if not tekst and kol.reserve then
		local r, _, s, c = formaterDel(kol.reserve, rad, ctx)
		if r then
			tekst = kol.reserve.tekst or r
			sortering, css = sortering or s, css or c
		end
	end
	if tekst and kol.rediger and ctx.rediger then
		local maal = redigeringsmaal(kol, rad)
		if maal then tekst = tekst .. ' <small>[[d:' .. maal .. '|✎]]</small>' end
	end
	if kol.tillegg then
		local t = formaterDel(kol.tillegg, rad, ctx)
		if t then tekst = tekst and (tekst .. (kol.tillegg.mellom or ' ') .. t) or t end
	end
	if kol.kilder and rad.utsagn then
		local refs = kilde.lagRefTagger(ctx.frame, rad.utsagn, {
			qid = rad.element, pid = rad.egenskap, kontekst = ctx.kildeKontekst,
			maksKilder = type(kol.kilder) == 'table' and kol.kilder.maks or nil,
		})
		if refs ~= '' then tekst = (tekst or '') .. refs end
	end
	if kol.merknader and ctx.merknader and rad.utsagn then
		local m = ctx.merknader.hent(rad)
		if m and m ~= '' then
			tekst = (tekst and tekst ~= '') and (tekst .. '<br>' .. m) or m
		end
	end
	return tekst, sortering, css
end

-- Deler og dynamiske kolonner -------------------------------------------------------------------------

local ETIKETT_SPRAAK = require('Modul:WikidataKjerne/sprak').etiketter

--- Delene (P527) av et element, eventuelt filtrert på P31-klasse eller et etikettmønster.
-- @return { { qid = 'Q…', fangst = tekst fra mønsteret | qid }, … }
local function delerAv(qid, spec)
	local ut = {}
	for _, st in ipairs(kjerne.hentBesteUtsagn(qid, spec.egenskap or 'P527')) do
		local del = kjerne.snakId(st.mainsnak)
		if del then
			local treff
			if spec.klasse then
				local funnet, uavklart = kjerne.sjekkInstansAv(del, { spec.klasse })
				if uavklart then mw.addWarning('Kunne ikke kontrollere klassen for ' .. del .. '. Delen er utelatt.') end
				if funnet then treff = del end
			elseif spec.etikett then
				local nummer = kjerne.kvalifikatorVerdi(st, 'P1545')
				if type(nummer) == 'string' and nummer:match('^[1-9]%d*$') then treff = nummer end
				for _, spraak in ipairs(ETIKETT_SPRAAK) do
					if treff then break end
					local lbl = kjerne.hentEtikettPaaSpraak(del, spraak)
					local fangst = lbl and lbl:match(spec.etikett)
					if fangst then treff = fangst break end
				end
			else
				treff = del
			end
			if treff then table.insert(ut, { qid = del, fangst = treff }) end
		end
	end
	return ut
end

local function utvidDynamiske(kolonner, qid, krev)
	local ut = {}
	for _, kol in ipairs(kolonner) do
		if kol.dynamisk then
			local dyn = kol.dynamisk
			local deler = delerAv(qid, dyn.deler)
			if dyn.deler.etikett then
				table.sort(deler, function(a, b)
					return (tonumber(a.fangst) or 0) < (tonumber(b.fangst) or 0)
				end)
			end
			for i, d in ipairs(deler) do
				local k = definisjon.dypKopi(kol)
				k.dynamisk = nil
				k.id = (kol.id or 'del') .. i
				local nr = dyn.deler.etikett and d.fangst or tostring(i)
				k.overskrift = kjerne.formaterMal(dyn.overskrift or kol.overskrift or '$1', nr)
				-- Utsagnene i delen, slått opp på hovedverdien (f.eks. utøveren)
				k._oppslag = {}
				k._element, k._egenskap = d.qid, dyn.rader or 'P710'
				for _, st in ipairs(kjerne.hentBesteUtsagn(d.qid, dyn.rader or 'P710')) do
					local id = kjerne.snakId(st.mainsnak)
					if id and not k._oppslag[id] and (not krev or kilde.harGyldigKilde(st)) then
						k._oppslag[id] = st
					end
				end
				table.insert(ut, k)
			end
		else
			table.insert(ut, kol)
		end
	end
	return ut
end

-- Rader -----------------------------------------------------------------------------------------------

local function sorteringsSpec(def)
	if not def.sorter then return nil end
	local s = type(def.sorter) == 'table' and def.sorter or { kolonne = def.sorter }
	if s.kvalifikator then
		return { kvalifikator = s.kvalifikator, tall = (s.tall ~= false), synkende = s.synkende }
	end
	local k = finnKolonne(def.kolonner, s.kolonne)
	if k and k.verdi and k.verdi.kvalifikator then
		return { kvalifikator = k.verdi.kvalifikator, tall = (s.tall ~= false), synkende = s.synkende }
	end
	return nil
end

--- Henter radene: utsagnene `rader.egenskap` på elementet (eller elementene fra en radkilde),
-- sortert og eventuelt etterbehandlet. Returnerer rader eller nil, feilmelding.
local function hentRader(def, qid, ctx)
	local tid, feil
	local utenDatoer = not (ctx.args.dato or ctx.args.fra or ctx.args.til)
	if def.rader.tidsregel and not (def.rader.tidValgfri and utenDatoer) then
		-- Med rader.tidValgfri viser en tabell uten datoer alle perioder.
		tid, feil = tidsutvalg.les(def.rader.tidsregel, ctx.args)
		if not tid then return nil, feil end
		tid.aapenSlutt = def.rader.aapenSlutt == true
	elseif def.rader.kilde == 'indeks' and (ctx.args.dato or ctx.args.fra or ctx.args.til) then
		return nil, 'Velg en tidsregel i oppskriften før du oppgir datoer.'
	end
	local elementer, ekstraHvor = { qid }, nil
	if def.rader.kilde then
		local res, feil = domeneFunksjon(ctx.domene, 'radkilder', def.rader.kilde)(ctx)
		if not res then return nil, feil end
		elementer, ekstraHvor = res.elementer or {}, res.hvor
	end
	local hvor = def.rader.hvor
	if ekstraHvor then
		hvor = definisjon.slaaSammen(hvor or {}, ekstraHvor)
	end
	local rader, usikre, tvetydige, eksempel = samling.rader(elementer, {
		property = def.rader.egenskap, hvor = hvor, rang = def.rader.rang, velg = def.rader.velg,
		utenKvalifikator = def.rader.utenKvalifikator,
		utelat = def.rader.kilde == 'indeks' and utvalg.unntak(ctx.args.utelat_hendelse) or nil,
		kilde = ctx.krevKilde and 'krev' or nil, sorter = sorteringsSpec(def),
	}, tid, def.rader.radtype)
	if usikre > 0 then
		mw.addWarning('Kunne ikke avgjøre tidspunktet for ' .. usikre .. ' utsagn, blant annet på [[d:' .. eksempel.usikker .. ']]. Listen kan være ufullstendig.')
	end
	if tvetydige > 0 then
		mw.addWarning('Flere utsagn passer for ' .. tvetydige .. ' elementer, blant annet [[d:' .. eksempel.tvetydig .. ']]. Disse er utelatt. Prøv rad=utsagn.')
	end
	if def.rader.behandle then
		rader = domeneFunksjon(ctx.domene, 'behandlere', def.rader.behandle)(rader, ctx) or rader
	end
	return rader
end

-- Manuelle merknader ---------------------------------------------------------------------------------

local function lesMerknader(tekst)
	local perUtsagn, perAar, perElement, tidslinje = {}, {}, {}, {}
	local bruktUtsagn, bruktAar, bruktElement = {}, {}, {}
	local function leggTil(tbl, nokkel, val)
		tbl[nokkel] = tbl[nokkel] and (tbl[nokkel] .. ' ' .. val) or val
	end
	if tekst and tekst ~= '' then
		for linje in (tostring(tekst) .. '\n'):gmatch('(.-)\r?\n') do
			local t = mw.text.trim((linje:gsub('^%s*%*%s*', '')))
			if t ~= '' then
				local sid, stxt = t:match('^(Q[1-9]%d*%$[^:%s]+)%s*:%s*(.+)$')
				if sid then
					leggTil(perUtsagn, sid, mw.text.trim(stxt))
				else
					local qid, aar, atxt = t:match('^(Q[1-9]%d*)%s*%((%-?%d+)%)%s*:%s*(.+)$')
					if qid then
						leggTil(perAar, qid .. ':' .. aar, mw.text.trim(atxt))
					else
						local qid2, qtxt = t:match('^(Q[1-9]%d*)%s*:%s*(.+)$')
						if qid2 then
							leggTil(perElement, qid2, mw.text.trim(qtxt))
						else
							local fra, til, ptxt = t:match('^(%-?%d+)%s*–%s*(%-?%d+)%s*:%s*(.+)$')
							if not fra then
								fra, til, ptxt = t:match('^(%-?%d+)%s*%-%s*(%-?%d+)%s*:%s*(.+)$')
							end
							if fra then
								table.insert(tidslinje, {
									aar = tonumber(fra),
									sluttAar = tonumber(til),
									periode = fra .. '–' .. til,
									tekst = mw.text.trim(ptxt),
								})
							else
								local enAar, etxt = t:match('^(%-?%d+)%s*:%s*(.+)$')
								if enAar then
									table.insert(tidslinje, {
										aar = tonumber(enAar),
										periode = enAar,
										tekst = mw.text.trim(etxt),
									})
								elseif mw.addWarning then
									mw.addWarning('Kunne ikke tolke merknad: «' .. mw.text.nowiki(t) .. '»')
								end
							end
						end
					end
				end
			end
		end
	end
	local dato = require('Modul:WikidataKjerne/dato')
	local api = {
		tidslinje = tidslinje,
		harNoen = next(perUtsagn) ~= nil or next(perAar) ~= nil or next(perElement) ~= nil or #tidslinje > 0,
	}
	function api.hent(rad, ekstraAar, ekstraUtsagn)
		local deler = {}
		local function samle(tbl, brukt, key)
			if key and tbl[key] then
				brukt[key] = true
				table.insert(deler, tbl[key])
			end
		end
		local utsagnListe = ekstraUtsagn or (rad.utsagn and { rad.utsagn } or {})
		for _, st in ipairs(utsagnListe) do
			samle(perUtsagn, bruktUtsagn, st and st.id)
		end
		local qider, settQ = {}, {}
		local function leggQ(q)
			if q and not settQ[q] then settQ[q] = true; table.insert(qider, q) end
		end
		leggQ(rad.element)
		if rad.utsagn then leggQ(kjerne.snakId(rad.utsagn.mainsnak)) end
		local aar = ekstraAar
		if not aar and rad.utsagn then
			local tv = kjerne.kvalifikatorVerdi(rad.utsagn, { 'P580', 'P585' })
			local d = tv and dato.parsTid(tv)
			if d then aar = tostring(d.fKr and -d.aar or d.aar) end
		end
		for _, q in ipairs(qider) do
			if aar then samle(perAar, bruktAar, q .. ':' .. tostring(aar)) end
			samle(perElement, bruktElement, q)
		end
		return #deler > 0 and table.concat(deler, '; ') or nil
	end
	function api.advarUbrukte()
		if not mw.addWarning then return end
		local ubrukte = {}
		for k in pairs(perUtsagn) do if not bruktUtsagn[k] then table.insert(ubrukte, k) end end
		for k in pairs(perAar) do if not bruktAar[k] then table.insert(ubrukte, k) end end
		for k in pairs(perElement) do if not bruktElement[k] then table.insert(ubrukte, k) end end
		table.sort(ubrukte)
		for _, k in ipairs(ubrukte) do
			mw.addWarning('Merknad fant ingen rad for «' .. mw.text.nowiki(k) .. '».')
		end
	end
	return api
end

-- Én tabell -----------------------------------------------------------------------------------------

local function byggTabell(def, qid, ctx)
	local rader, feil = hentRader(def, qid, ctx)
	if not rader then return nil, feil end
	local harData = false
	for _, r in ipairs(rader) do if not r.merknad then harData = true break end end
	if not harData then return nil end

	local kolonner = utvidDynamiske(def.kolonner, qid, ctx.krevKilde)

	-- Lag alle celler først, så tomme kolonner (skjulTom) kan utelates
	local celler = {}
	for i, rad in ipairs(rader) do
		if not rad.merknad then
			celler[i] = {}
			local hovedId = kjerne.snakId(rad.utsagn and rad.utsagn.mainsnak)
			for j, kol in ipairs(kolonner) do
				local r = rad
				if kol._oppslag then
					local u = hovedId and kol._oppslag[hovedId] or nil
					r = { utsagn = u, element = u and kol._element, egenskap = kol._egenskap, felt = rad.felt }
				end
				local tekst, sortering, css = lagCelle(kol, r, ctx)
				celler[i][j] = { tekst = tekst, sortering = sortering, css = css }
			end
		end
	end
	local synlige = {}
	for j, kol in ipairs(kolonner) do
		local vis = not kol.skjulTom
		if not vis then
			for i in pairs(celler) do
				if celler[i][j].tekst then vis = true break end
			end
		end
		if vis then table.insert(synlige, j) end
	end

	local t = def.tabell or {}
	local tbl = mw.html.create('table'):addClass(t.klasse or 'wikitable'):addClass('wd-tabell')
	for k, v in pairs(t.css or {}) do tbl:css(k, v) end

	if def.tittel and ctx.visTittel then
		local spec = type(def.tittel) == 'table' and def.tittel or { tekst = def.tittel }
		local navn
		if spec.format then
			local r = formater.formaterSnak(elementSnak(qid), spec.format, { element = qid, formatere = ctx.domene, krevKilde = ctx.krevKilde, frame = ctx.frame })
			navn = r and r.tekst
		end
		tbl:tag('caption'):wikitext(kjerne.formaterMal(spec.tekst, navn or kjerne.hentLenke(qid) or qid))
	end

	if t.overskrifter ~= false then
		local hode = tbl:tag('tr')
		for _, j in ipairs(synlige) do
			hode:tag('th'):attr('scope', 'col'):wikitext(kolonner[j].overskrift or '')
		end
	end

	local stilKol = def.radstil and finnKolonne(kolonner, def.radstil.kolonne)
	for i, rad in ipairs(rader) do
		local tr = tbl:tag('tr')
		if rad.merknad then
			tr:addClass('wd-rad-merknad')
			tr:tag('td'):attr('colspan', #synlige):wikitext(rad.merknad)
		else
			if rad.klasse then tr:addClass(rad.klasse) end
			for k, v in pairs(rad.css or {}) do tr:css(k, v) end
			if stilKol then
				local v = verdierFor(stilKol.verdi, rad)[1]
				local r = v and formater.formaterSnak(v.snak, def.radstil.format, { formatere = ctx.domene, krevKilde = ctx.krevKilde, utsagn = v.utsagn })
				if r then
					if type(r.tekst) == 'string' and r.tekst:match('^wd%-') then
						tr:addClass(r.tekst)
					else
						tr:css('background-color', r.tekst)
					end
				end
			end
			for _, j in ipairs(synlige) do
				local kol, celle = kolonner[j], celler[i][j]
				local td = tr:tag('td')
				if kol.klasse then td:addClass(kol.klasse) end
				if kol.justering == 'venstre' then td:attr('align', 'left')
				elseif kol.justering == 'midt' then td:attr('align', 'center') end
				for k, v in pairs(kol.css or {}) do td:css(k, v) end
				for k, v in pairs(celle.css or {}) do td:css(k, v) end
				-- Datoer og tall sorteres etter verdi, ikke teksten («2. mai» før «10. mai»)
				if celle.sortering and celle.sortering ~= '' then td:attr('data-sort-value', celle.sortering) end
				td:wikitext(celle.tekst or kol.tom or '')
			end
		end
	end
	return tostring(tbl)
end

-- Inngang -------------------------------------------------------------------------------------------

local function feilmelding(tekst)
	return '<span class="error">' .. tekst .. '</span>'
end

--- Lager en tabell eller en serie tabeller. Eksempelvis gir {{#invoke:Tabell/motor|vis|løp}}
-- resultatene for løpet som er knyttet til siden.
function p.vis(frame, oppskrift, liste)
	local navn = mw.text.trim(tostring(frame.args[1] or ''))
	local def, domene, problemer = p.lastDefinisjon(oppskrift or navn)
	definisjon.advar(problemer, 'Modul:Tabell/' .. navn)

	local args = definisjon.lesArgumenter(frame, { posisjonelle = true, kunForelder = oppskrift })
	if def.parametre and def.parametre.element and args[def.parametre.element] and not args.qid then
		args.qid = args[def.parametre.element]
	end
	local qid, info = definisjon.finnElement(frame, args, { posisjon = true })
	if not qid then
		if info.ugyldig and mw.addWarning then
			mw.addWarning('Modul:Tabell/motor: «' .. mw.text.nowiki(info.ugyldig) .. '» er ikke en gyldig Wikidata-ID')
		end
		return def.feilElement or 'Fant ingen Wikidata-objekt.'
	end

	local tittel = mw.title.getCurrentTitle()
	local erArtikkel = tittel and tittel.namespace == 0
	local kategorier, katSett, fotnoter = {}, {}, {}
	local merknader = lesMerknader(args.merknader)
	local ctx = {
		frame = frame,
		args = args,
		qid = qid,
		domene = domene,
		def = def,
		kildeKontekst = kilde.nyKontekst(qid),
		krevKilde = args.kun_kildebelagt == 'ja',
		visTittel = args.tittel ~= 'nei',
		rediger = args.rediger ~= 'nei',
		merknader = merknader,
		tidsmerknader = merknader.tidslinje,
	}
	--- Vedlikeholdskategori (feil på datasider, mangler i Wikidata). Følger bryteren «vedlikehold».
	-- Feil på en dataside angår artikkelen også når malen har en egen Q-ID.
	local vedlikehold = require('Modul:WikidataKjerne/kategori').vedlikeholdAktiv()
	function ctx.kategori(katNavn, gjelderSiden)
		if vedlikehold and erArtikkel and (gjelderSiden or not info.egendefinert) and katNavn and not katSett[katNavn] then
			katSett[katNavn] = true
			table.insert(kategorier, '[[Kategori:' .. katNavn .. ']]')
		end
	end
	function ctx.fotnote(tekst)
		if tekst and tekst ~= '' then table.insert(fotnoter, tekst) end
	end

	local innhold
	local erTabell = false
	if def.deltabeller then
		local ut = {}
		for _, del in ipairs(delerAv(qid, def.deltabeller)) do
			local tabell = byggTabell(def, del.qid, ctx)
			if tabell then
				erTabell = true
				local deltittel = kjerne.rensTekst(kjerne.hentEtikettRen(del.qid) or del.qid)
				table.insert(ut, kjerne.formaterMal(def.deltabeller.tittel or "'''$1'''", deltittel))
				table.insert(ut, tabell)
			end
		end
		innhold = #ut > 0 and table.concat(ut, '\n\n') or (def.tom or '')
	else
		local tabell, feil
		if liste then
			local rader
			rader, feil = hentRader(def, qid, ctx)
			if rader then
				tabell = require('Modul:WikidataKjerne/radliste').vis(rader, def.kolonner, lagCelle, ctx, liste.mal)
			end
		else
			tabell, feil = byggTabell(def, qid, ctx)
			erTabell = tabell ~= nil
		end
		innhold = tabell or (feil and feilmelding(feil)) or def.tom or ''
		if tabell and def.fotnote then
			table.insert(fotnoter, 1, kjerne.formaterMal(def.fotnote, qid))
		end
	end
	if merknader.harNoen then merknader.advarUbrukte() end
	if #fotnoter > 0 and innhold ~= '' then
		innhold = innhold .. '<div class="wd-tabell-fotnote">' .. table.concat(fotnoter, ' ') .. '</div>'
	end
	local ts = erTabell and frame:extensionTag('templatestyles', '', { src = 'Modul:Tabell/styles.css' }) or ''
	return ts .. innhold .. table.concat(kategorier)
end

--- Viser eventuelle feil i definisjonen og forklarer hvor hver kolonne henter opplysningene fra.
function p.dok(frame, oppskrift)
	local navn = mw.text.trim(tostring(frame.args[1] or ''))
	local def, _, problemer = p.lastDefinisjon(oppskrift or navn)
	local function beskriv(spec)
		local v = spec and spec.verdi
		if not v then return '' end
		local tekst
		if v.felt then return 'beregnet felt «' .. v.felt .. '»' end
		if v.element then
			tekst = 'radens element'
		elseif v.hoved then
			tekst = 'hovedverdi'
		else
			local pids = {}
			for _, pid in ipairs(type(v.kvalifikator) == 'table' and v.kvalifikator or { v.kvalifikator }) do
				table.insert(pids, '[[d:Property:' .. pid .. '|' .. pid .. ']]')
			end
			tekst = 'kvalifikator ' .. table.concat(pids, ' eller ')
		end
		local pid = v.wikidata and v.wikidata.property or v.egenskap
		if pid then tekst = tekst .. ' → [[d:Property:' .. pid .. '|' .. pid .. ']]' end
		return tekst .. (v.velg and v.velg ~= 'første' and (' (' .. v.velg .. ')') or '')
	end
	local rader = def.rader or {}
	local ut = {
		definisjon.dokProblemer(problemer) .. (def.beskrivelse and (def.beskrivelse .. '\n\n') or '')
			.. 'Opplysningene kommer fra utsagn om [[d:Property:' .. tostring(rader.egenskap) .. '|' .. tostring(rader.egenskap) .. ']].'
			.. (rader.tidsregel and (' Tidsregel «' .. rader.tidsregel .. '».') or '')
			.. (rader.aapenSlutt and ' «Ingen verdi» som sluttdato regnes som en pågående periode.' or '')
			.. (rader.kilde and (' Funksjonen «' .. rader.kilde .. '» finner elementene.') or '')
			.. (def.deltabeller and (' Hver del får sin egen tabell (' .. (def.deltabeller.egenskap or 'P527')
				.. (def.deltabeller.klasse and (', P31 = ' .. def.deltabeller.klasse) or '') .. ').') or '')
			.. (def.sorter and (' Radene sorteres etter «' .. tostring(type(def.sorter) == 'table' and (def.sorter.kolonne or def.sorter.kvalifikator) or def.sorter) .. '».') or '')
			.. (rader.behandle and (' Funksjonen «' .. rader.behandle .. '» bearbeider radene.') or ''),
		'{| class="wikitable"',
		'! Kolonne !! Hvor kommer opplysningen fra? !! Format !! Reserveverdi eller tillegg !! Fotnoter',
	}
	for _, kol in ipairs(def.kolonner or {}) do
		local henter = beskriv(kol)
		if kol.dynamisk then
			local d = kol.dynamisk.deler
			henter = 'én kolonne per del (' .. (d.etikett and ('etikett «' .. d.etikett .. '»') or d.klasse or 'alle') .. '), ' .. henter
		end
		local reserve = kol.reserve and (beskriv(kol.reserve) .. ' → ' .. (kol.reserve.format or 'lenke')) or ''
		local tillegg = kol.tillegg and ((reserve ~= '' and '; ' or '') .. '+ ' .. beskriv(kol.tillegg) .. ' → ' .. (kol.tillegg.format or 'lenke')) or ''
		table.insert(ut, '|-\n| ' .. mw.text.nowiki(kol.overskrift or kol.id or '') .. ' || ' .. henter
			.. ' || ' .. (kol.verdi and not kol.verdi.felt and (kol.format or 'lenke') or '–')
			.. ' || ' .. reserve .. tillegg .. ' || ' .. (kol.kilder and 'ja' or ''))
	end
	table.insert(ut, '|}')
	return table.concat(ut, '\n')
end

return p
