-- Malforfatteren velger felt i #invoke. Artikkelen gir bare vanlige malparametre.
local p = {}
local egenskaper = require('Modul:WikidataKjerne/egenskaper')
local formater = require('Modul:WikidataKjerne/formater')
local tidsutvalg = require('Modul:WikidataKjerne/tidsutvalg')

local bokser = {
	bygning = 'bilde land kommune arkitekt byggeår høyde nettsted',
	historisk_bygning = 'bilde land kommune arkitekt byggeår vern nettsted',
	bok = 'bilde forfatter utgitt språk sjanger oversetter verk',
	primstavdag = 'bilde dato til_minne_om',
}
local boksKategorier = {
	primstavdag = { { fast = 'Primstavdager' } },
}
local boksBildeHvor = {
	primstavdag = { P3831 = 'Q143386377' },
}
local boksFeltOverstyring = {
	primstavdag = {
		dato = {
			property = 'P31',
			rang = 'alle',
			hvor = { verdi = 'Q143376818', P837 = true },
			fraKvalifikator = 'P837',
			format = 'lenke',
			velg = 'alle',
			kilde = 'vis',
			reserve = { property = 'P837', format = 'lenke', velg = 'alle', kilde = 'vis' },
		},
	},
}
local tabeller = {
	individuell_tid = 'løp', stafett = 'stafett', heat = 'heat', innledende_heat = 'innledende_heat',
	semifinaler = 'semifinaler', teknisk = 'teknisk', verv = 'verv', befolkning = 'befolkning',
	embete = 'embete',
}
local samlinger = {
	bibliografi = { 'P50', 'utgivelsesår tittel sjanger språk kilder' },
	utgivelser = { 'P629', 'utgivelsesår tittel språk oversetter kilder' },
	bygninger = { 'P131', 'tittel arkitekt byggeår vern kilder' },
}

-- En mal uten egen tittel trenger også en beskrivelse i det visuelle redigeringsverktøyet.
local beskrivelser = {
	samling = 'Viser opplysninger om elementer som har en bestemt tilknytning til emnet.',
	bygning = 'Viser opplysninger om en bygning.',
	historisk_bygning = 'Viser opplysninger om en historisk bygning, blant annet vernestatus.',
	bok = 'Viser opplysninger om en bok. Sjekk om elementet gjelder verket eller en bestemt utgave.',
	primstavdag = 'Viser opplysninger om en merkedag på primstaven.',
	tom = 'Viser feltene du har valgt i oppskriften.',
	individuell_tid = 'Viser resultatene i en individuell konkurranse på tid.',
	stafett = 'Viser stafettresultatene med én rad for hvert lag.',
	heat = 'Viser en egen resultatliste for hver del av øvelsen.',
	innledende_heat = 'Viser resultatene fra de innledende heatene.',
	semifinaler = 'Viser resultatene fra semifinalene.',
	teknisk = 'Viser resultatene i hopp eller kast med én kolonne for hvert forsøk.',
	verv = 'Viser hvilke verv og stillinger en person har hatt.',
	embete = 'Viser hvem som har hatt et embete, én rad per periode, med mulighet for manuelle merknader.',
	befolkning = 'Viser hvordan folketallet har endret seg over tid.',
	bibliografi = 'Viser verk av en forfatter. Oppgi elementer eller bruk en dataside.',
	utgivelser = 'Viser utgaver av et verk. Oppgi elementer eller bruk en dataside.',
	bygninger = 'Viser bygninger i et område. Oppgi elementer eller bruk en dataside.',
}

local function sjekk(ok, tekst)
	if not ok then error(tekst, 0) end
end

local function hentFelt(id, a, n)
	local rad = egenskaper.felt(id)
	if not rad and id:match('^P[1-9]%d*$') then
		sjekk(a['format' .. n], 'Velg format' .. n .. ' for ' .. id)
		rad = { id = id, label = id, param = { id }, wikidata = { property = id, velg = 'beste', kilde = 'vis' } }
	end
	sjekk(rad, 'Ukjent felt «' .. id .. '». Kontroller feltnavnet eller bruk en P-ID.')
	local spec = rad.wikidata
	rad.label = a['etikett' .. n] or rad.label
	spec.format = a['format' .. n] or spec.format
	spec.kilde = a['kilde' .. n] or spec.kilde
	sjekk(formater.finn(spec.format), 'Ukjent format for ' .. id)
	sjekk(spec.kilde == 'vis' or spec.kilde == 'skjul' or spec.kilde == 'krev', 'Velg vis, skjul eller krev for ' .. id)
	return rad
end

local function numre(a, prefix, standard)
	local ut, sett = {}, {}
	for key, id in pairs(a) do
		local n = key:match('^' .. prefix .. '([1-9]%d*)$')
		if n then
			sjekk(not sett[id], 'Gjentatt felt eller kolonne «' .. id .. '»')
			sett[id] = true
			table.insert(ut, { n = tonumber(n), id = id })
		end
	end
	table.sort(ut, function(x, y) return x.n < y.n end)
	if #ut == 0 then
		for id in (standard or ''):gmatch('%S+') do table.insert(ut, { n = #ut + 1, id = id }) end
	end
	return ut
end

local function boks(a)
	local standard = bokser[a.grunnlag]
	sjekk(standard or a.grunnlag == 'tom', 'Ukjent grunnlag. Velg bygning, historisk_bygning, bok, primstavdag eller tom.')
	local skjema = { klasse = 'oppskrift', malNavn = a.tittel or a.grunnlag, rader = {} }
	if boksKategorier[a.grunnlag] then skjema.kategorier = boksKategorier[a.grunnlag] end
	local bildeHvor = boksBildeHvor[a.grunnlag]
	local overstyring = boksFeltOverstyring[a.grunnlag]
	for _, felt in ipairs(numre(a, 'felt', standard)) do
		if felt.id == 'bilde' then
			skjema.bilde = { property = 'P18', hvor = bildeHvor, param = { 'bilde' }, tekst = { 'bildetekst' }, bredde = { 'bildestørrelse' } }
		elseif felt.id == 'kart' then
			-- Koordinater (P625) og kart vises nederst, uansett nummer.
			skjema.kart = { standardZoom = 15 }
		else
			local rad = hentFelt(felt.id, a, felt.n)
			if overstyring and overstyring[felt.id] then
				local ov = overstyring[felt.id]
				local spec = {}
				for k, v in pairs(ov) do spec[k] = v end
				spec.format = a['format' .. felt.n] or spec.format
				spec.kilde = a['kilde' .. felt.n] or spec.kilde
				rad.wikidata = spec
			end
			table.insert(skjema.rader, rad)
		end
	end
	sjekk(#skjema.rader > 0 or skjema.kart, 'Legg til minst ett felt med felt1=…')
	return skjema
end

-- Disse kolonnene leser selve relasjonen, for eksempel tiltredelsen i ett verv.
-- En kvalifikator på samme utsagn kan ha en annen verdi i neste periode.
local function samlingskolonner(maler)
	maler.navn = { id = 'navn', overskrift = 'Navn', verdi = { element = true }, format = 'lenke' }
	maler.relasjon = { id = 'relasjon', overskrift = 'Tilknytning', verdi = { hoved = true }, format = 'lenke' }
	maler.fra = { id = 'fra', overskrift = 'Fra', verdi = { kvalifikator = 'P580' }, format = 'dato' }
	maler.til = { id = 'til', overskrift = 'Til', verdi = { kvalifikator = 'P582' }, format = 'dato' }
	maler.tidspunkt = { id = 'tidspunkt', overskrift = 'Tidspunkt', verdi = { kvalifikator = 'P585' }, format = 'dato' }
end

local function samlingsrader(a, sam)
	if a.grunnlag == 'samling' then
		sjekk(a.relasjon and a.relasjon:match('^P[1-9]%d*$'), 'Oppgi en relasjon, for eksempel relasjon=P39.')
		sjekk(not a.rad or a.rad == 'element' or a.rad == 'utsagn', 'Velg rad=element eller rad=utsagn.')
		sjekk(not a.tidsregel or tidsutvalg.type(a.tidsregel), 'Ukjent tidsregel.')
		local aapen = a['åpen_slutt']
		sjekk(not aapen or aapen == 'ja' or aapen == 'nei', 'Skriv åpen_slutt=ja eller nei.')
		local tidstype = tidsutvalg.type(a.tidsregel)
		sjekk(aapen ~= 'ja' or tidstype == 'dato' or tidstype == 'periode',
			'åpen_slutt=ja krever tidsregel=på_dato, overlapper eller i_periode.')
		local valgfri = a.valgfri_tid
		sjekk(not valgfri or valgfri == 'ja' or valgfri == 'nei', 'Skriv valgfri_tid=ja eller nei.')
		sjekk(valgfri ~= 'ja' or a.tidsregel, 'valgfri_tid=ja krever en tidsregel.')
		return { egenskap = a.relasjon, rang = 'alle', kilde = 'indeks',
			tidsregel = a.tidsregel, radtype = a.rad or 'utsagn', aapenSlutt = aapen == 'ja' or nil,
			tidValgfri = valgfri == 'ja' or nil }
	end
	-- Velg ett utsagn per verk, utgave eller bygning etter at målet er kontrollert.
	return { egenskap = sam[1], rang = 'beste', velg = 'beste', kilde = 'indeks', behandle = a.grunnlag }
end

local function tabell(a, motor)
	local sam = samlinger[a.grunnlag]
	local generell = a.grunnlag == 'samling'
	local skjema
	if generell or sam then
		skjema = {
			formater = 'samling', rader = samlingsrader(a, sam), beskrivelse = a.beskrivelse,
			tabell = { klasse = 'wikitable sortable' }, tom = 'Ingen treff.', kolonner = {},
		}
	else
		sjekk(tabeller[a.grunnlag], 'Ukjent tabellgrunnlag «' .. a.grunnlag .. '»')
		skjema = motor.lastDefinisjon(tabeller[a.grunnlag])
	end
	if a.tittel then skjema.tittel = a.tittel end
	local standardfelt = generell and 'navn relasjon kilder' or (sam and sam[2])
	local valg = numre(a, 'kolonne', standardfelt)
	if #valg > 0 then
		local maler = {
			kilder = { id = 'kilder', overskrift = 'Kilder', kilder = true },
			tittel = { id = 'tittel', overskrift = 'Tittel', verdi = { element = true }, format = 'lenke' },
		}
		if generell then
			samlingskolonner(maler)
		else
			maler.bane = { id = 'bane', overskrift = 'Bane', verdi = { kvalifikator = 'P1545' }, format = 'tekst' }
			maler.regjering = { id = 'regjering', overskrift = 'Regjering', verdi = { kvalifikator = 'P5054' }, format = 'lenke', skjulTom = true }
			maler.valgkrets = { id = 'valgkrets', overskrift = 'Valgkrets', verdi = { kvalifikator = 'P768' }, format = 'lenke', skjulTom = true }
			maler.utnevnt = { id = 'utnevnt', overskrift = 'Utnevnt av', verdi = { kvalifikator = { 'P748', 'P1027' } }, format = 'lenke', skjulTom = true }
			maler.organisasjon = { id = 'organisasjon', overskrift = 'Organisasjon', verdi = { kvalifikator = 'P2389' }, format = 'lenke', skjulTom = true }
		end
		for _, kol in ipairs(skjema.kolonner) do maler[kol.id] = kol end
		maler.plassering, maler.rekord = maler.plass, maler.merknad
		local sett = {}
		if maler.kilde and not maler.kilde.verdi then maler.kilde = maler.kilder end
		skjema.kolonner = {}
		for _, felt in ipairs(valg) do
			local id, n = felt.id, felt.n
			local kol = maler[id]
			local kval = a['kvalifikator' .. n]
			if kval then
				sjekk(not kol and id ~= 'qid' and id:match('^[%a_\128-\255][%w_\128-\255]*$'), 'Gi kvalifikatoren et eget kort navn, for eksempel nummer.')
				sjekk(kval:match('^P[1-9]%d*$') and a['format' .. n], 'Oppgi P-nummer og format for ' .. id)
				kol = { id = id, overskrift = id, verdi = { kvalifikator = kval, velg = 'alle' } }
			end
			if not kol and (generell or sam or id:match('^P')) then
				-- Et vanlig oppslag på personen kan gi dagens opplysninger på en historisk rad.
				sjekk(not a.tidsregel or id == 'født', 'Bruk en kvalifikator på det daterte utsagnet for «' .. id .. '».')
				local r = hentFelt(id, a, n)
				local v = (generell or sam) and { element = true, wikidata = r.wikidata } or { kvalifikator = id }
				if r.wikidata.velg == 'alle' then v.velg = 'alle' end
				kol = { id = id, overskrift = r.label, verdi = v, format = r.wikidata.format }
			end
			sjekk(kol and not sett[kol.id], 'Ukjent eller gjentatt kolonne «' .. id .. '»')
			sett[kol.id] = true
			kol.overskrift = a['etikett' .. n] or kol.overskrift
			kol.format = a['format' .. n] or kol.format
			if id == 'rekord' then kol.kilder = nil end
			table.insert(skjema.kolonner, kol)
		end
		if sett.kilder then
			-- Når en egen kildekolonne er valgt, fjern fotnoter fra merknadskolonnen.
			for _, kol in ipairs(skjema.kolonner) do
				if kol.id ~= 'kilder' then kol.kilder = nil end
			end
		end
		if skjema.radstil and not sett[skjema.radstil.kolonne] then skjema.radstil = nil end
		local standard = skjema.sorter
		if type(standard) == 'table' then standard = standard.kolonne end
		if standard and not sett[standard] then skjema.sorter = nil end
	end
	if a.synkende then sjekk(a.sorter and (a.synkende == 'ja' or a.synkende == 'nei'), 'Angi sorter og synkende=ja eller nei') end
	if a.sorter then
		local id = not generell and a.sorter == 'plassering' and 'plass' or a.sorter
		local sorter = { kolonne = id, synkende = a.synkende == 'ja' }
		for _, kol in ipairs(skjema.kolonner) do
			if kol.id == id and (kol.format == 'dato' or kol.format == 'år') then sorter.tall = false end
		end
		skjema.sorter = sorter
	end
	local _, _, problemer = motor.lastDefinisjon(skjema)
	sjekk(#problemer == 0, table.concat(problemer, ' • '))
	return skjema
end

local function bygg(frame, erBoks, liste)
	local a = {}
	local generell = not erBoks and mw.text.trim(frame.args.grunnlag or '') == 'samling'
	for k, v in pairs(frame.args) do
		if type(k) == 'string' and mw.text.trim(v) ~= '' then
			local kjent = k == 'grunnlag' or k == 'tittel' or k == 'visning'
				or (liste and k == 'mal')
				or (generell and (k == 'beskrivelse' or k == 'relasjon' or k == 'tidsregel' or k == 'åpen_slutt' or k == 'valgfri_tid'
					or k == 'rad' or k:match('^kvalifikator%d+$')))
				or (not erBoks and (k == 'sorter' or k == 'synkende'))
				or k:match('^etikett%d+$') or k:match('^format%d+$')
				or (erBoks and (k:match('^felt%d+$') or k:match('^kilde%d+$')))
				or (not erBoks and k:match('^kolonne%d+$'))
			sjekk(kjent, 'Ukjent innstilling «' .. k .. '»')
			a[k] = mw.text.trim(v)
		end
	end
	sjekk(a.grunnlag, 'Angi grunnlag=…')
	local erSamling = a.grunnlag == 'samling' or samlinger[a.grunnlag]
	if liste then sjekk(erSamling, 'Dette grunnlaget bruker ingen dataside.') end
	if a.mal then
		sjekk(not a.mal:find('[%c:#{}%[%]|<>]'), 'Oppgi navnet på radmalen uten «Mal:».')
	end
	for k in pairs(a) do
		local n = k:match('(%d+)$')
		if n then
			sjekk(n:match('^[1-9]%d*$') and tonumber(n) <= 100, 'Velg nummer mellom 1 og 100.')
			local id = a[(erBoks and 'felt' or 'kolonne') .. n]
			sjekk(id, 'Angi felt eller kolonne for ' .. k)
			sjekk((id ~= 'bilde' and id ~= 'kart') or k == 'felt' .. n, 'Bruk bilde og kart uten ekstra feltvalg.')
		end
	end
	local motor = require(erBoks and 'Modul:Infoboks/motor' or 'Modul:Tabell/motor')
	local skjema = erBoks and boks(a) or tabell(a, motor)
	if a.visning == 'dok' then
		local dok = motor.dok(frame, skjema)
		if liste then return 'Viser ett punkt per rad' .. (a.mal and ' med malen «' .. a.mal .. '»' or '') .. '.\n\n' .. dok end
		return dok
	end
	if a.visning == 'templatedata' then
		local td
		if erBoks then
			td = motor.templatedataData(a.grunnlag, skjema)
			td.description = (a.tittel or beskrivelser[a.grunnlag]) .. ' Malen henter opplysninger fra Wikidata for felt du lar stå tomme.'
			td.params.blokker = nil
			for i, id in ipairs(td.paramOrder) do
				if id == 'blokker' then table.remove(td.paramOrder, i); break end
			end
		else
			td = { description = a.beskrivelse or a.tittel or beskrivelser[a.grunnlag], params = {
				qid = { label = 'Wikidata-element', description = 'Oppgi en Q-ID for å vise en annen tabell enn den som hører til siden.', type = 'string' },
				tittel = { label = 'Vis tittel', description = 'Skriv «nei» for å skjule tittelen.', type = 'line' },
				rediger = { label = 'Vis redigeringslenker', description = 'Skriv «nei» for å skjule lenkene til redigering på Wikidata.', type = 'line' },
				kun_kildebelagt = { label = 'Krev kilder', description = 'Skriv «ja» for å kreve kilde til opplysninger fra Wikidata.', type = 'line' },
				merknader = { label = 'Merknader', description = 'Én merknad per linje, for eksempel «Q12345 (1941): Avsatt», «Q67890: Fungerende» eller «1941–1945: Egen tidslinjepost».', type = 'content' },
			} }
			if liste then
				td.params.tittel, td.params.rediger = nil, nil
				td.params.qid.description = 'La feltet stå tomt for å bruke sidens eget element. Oppgi en Q-ID hvis listen gjelder et annet element.'
			end
			if erSamling then
				td.params.data = { label = 'Dataside', description = 'Oppgi hele sidetittelen, også navnerommet. Skill flere titler med komma.', type = 'wiki-page-name' }
				td.params.qid.description = 'Oppgi Q-ID for elementet som opplysningene skal vise til, for eksempel laget eller vervet.'
				td.params.elementer = { label = 'Elementer', type = 'line', description = 'Oppgi Q-ID-er med mellomrom. Bruk data i tillegg for å supplere en dataside.' }
				td.params.utelat = { label = 'Utelat elementer', type = 'line', description = 'Oppgi Q-ID-ene som skal utelates.' }
				td.params.utelat_hendelse = { label = 'Utelat enkeltutsagn', type = 'line',
					description = 'Oppgi ID-en til ett utsagn eller en nøkkel som Q11571@P54. Skill flere med mellomrom.' }
				local valgfri = a.valgfri_tid == 'ja'
				local hjelp = valgfri and 'La stå tom for å vise alle perioder.' or nil
				if tidsutvalg.type(a.tidsregel) == 'periode' then
					td.params.fra = { label = 'Første dag (ÅÅÅÅ-MM-DD)', type = 'date', required = not valgfri, description = hjelp }
					td.params.til = { label = 'Siste dag (ÅÅÅÅ-MM-DD)', type = 'date', required = not valgfri, description = hjelp }
				elseif a.tidsregel then
					td.params.dato = { label = 'Dato (ÅÅÅÅ-MM-DD)', type = 'date', required = not valgfri, description = hjelp }
				end
			end
		end
		return '<pre>' .. mw.text.encode('<templatedata>' .. mw.text.jsonEncode(td) .. '</templatedata>') .. '</pre>'
	end
	sjekk(not a.visning, 'Velg visning=dok eller visning=templatedata, eller fjern visning.')
	if erBoks then return motor.tegn(frame, a.grunnlag, nil, skjema) end
	return motor.vis(frame, skjema, liste and { mal = a.mal } or nil)
end

local function vis(frame, erBoks, liste)
	local ok, resultat = pcall(bygg, frame, erBoks, liste)
	if ok then return resultat end
	local tekst = 'Oppskrift: ' .. mw.text.nowiki(tostring(resultat))
	mw.addWarning(tekst)
	return '<span class="error">' .. tekst .. '</span>'
end
--- Lager en infoboks av feltene i oppskriften. Hvis du angir felt1, felt2 osv.,
-- erstatter listen alle standardfeltene. Eksempel: {{#invoke:WikidataOppskrift|infoboks|grunnlag=bok}}
function p.infoboks(frame) return vis(frame, true) end
--- Lager en tabell med valgte kolonner. Bruk visning=dok for å se hvor hver kolonne
-- henter opplysningene fra. Med visning=templatedata får du teksten til malsiden.
function p.tabell(frame) return vis(frame, false) end
--- Vis samme rader som i en tabell, enten som punkter eller med én mal per treff.
function p.forHver(frame) return vis(frame, false, true) end
return p
