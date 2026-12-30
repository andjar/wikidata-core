-- Bearbeidet fra https://no.wikipedia.org/w/index.php?oldid=26097249 (CC BY-SA 4.0), se ATTRIBUTION.md
-- Modul:Datoside/typer
-- Konfigurasjon for Modul:Datoside. Her bestemmes hvordan Wikidata-klasser
-- grupperes i typer, hvilke seksjoner siden har, og hvordan egenskaper omtales.
-- Endringer her slår gjennom på alle datosider uten at datasidene må endres.

return {
	-- Fjern aviser hvis wikien ikke har et tilsvarende arkiv.
	aviser = {
		fra = 1763, overskrift = 'Eksterne lenker',
		url = 'https://www.nb.no/search?mediatype=aviser&fromDate=$1&toDate=$1',
		tekst = 'Norske aviser fra $1',
	},

	-- Felles Listeria-side for merkedager fra Wikidata (P837), én rad per kalenderdag.
	-- Siden kan mangle uten at det gir feil; merkedager som allerede står i kalender.json
	-- filtreres ut automatisk.
	merkedagside = 'Mal:Wikidataindeks/v1/merkedager',

	-- Siste år der innledningen lenker til «den gregorianske kalenderen» (julianske
	-- datoer lenker alltid til «den julianske kalenderen»).
	kalenderLenkeTil = 1799,

	-- Største antall klasseoppslag (P279) per side, og hvor høyt det klatres.
	maksKlasseoppslag = 150,
	maksDybde = 6,

	-- Er det flere navn enn dette på én linje («tiltrådte som statssekretær»),
	-- vises antallet, og navnene kan foldes ut.
	maksNavn = 10,

	-- Typer i prioritert rekkefølge. Har et element flere klasser, vinner
	-- typen som står først. «utelat» står først, så uønskede elementer
	-- alltid holdes utenfor.
	typer = { 'utelat', 'person', 'hendelse', 'organisasjon', 'sted', 'verk', 'annet' },

	-- Kjente klasser. Klasser som ikke står her, slås opp via P279 til
	-- modulen treffer en klasse som står her.
	klasser = {
		-- Utelates
		Q39911 = 'utelat',    -- tiår
		Q577 = 'utelat',      -- år
		Q3186692 = 'utelat',  -- kalenderår
		Q578 = 'utelat',      -- århundre
		Q47150325 = 'utelat', -- kalenderdag i et bestemt år
		Q13406463 = 'utelat', -- Wikimedia-listeartikkel
		Q4167836 = 'utelat',  -- Wikimedia-kategori
		Q4167410 = 'utelat',  -- Wikimedia-pekerside
		Q14204246 = 'utelat', -- Wikimedia-prosjektside

		-- Personer
		Q5 = 'person',

		-- Hendelser
		Q1190554 = 'hendelse',  -- forekomst
		Q1656682 = 'hendelse',  -- hendelse
		Q16510064 = 'hendelse', -- sportsarrangement
		Q178561 = 'hendelse',   -- slag
		Q198 = 'hendelse',      -- krig
		Q40231 = 'hendelse',    -- valg
		Q3839081 = 'hendelse',  -- katastrofe
		Q171558 = 'hendelse',   -- ulykke
		Q906512 = 'hendelse',   -- skipsforlis
		Q744913 = 'hendelse',   -- flyulykke
		Q131569 = 'hendelse',   -- traktat
		Q7748 = 'hendelse',     -- lov
		Q43109 = 'hendelse',    -- folkeavstemning

		-- Organisasjoner
		Q43229 = 'organisasjon',  -- organisasjon
		Q4830453 = 'organisasjon', -- virksomhet
		Q783794 = 'organisasjon',  -- selskap

		-- Steder og byggverk
		Q2221906 = 'sted', -- geografisk lokalitet
		Q56061 = 'sted',   -- administrativ enhet
		Q486972 = 'sted',  -- bosetning
		Q41176 = 'sted',   -- bygning
		Q811979 = 'sted',  -- byggverk

		-- Verk
		Q17537576 = 'verk', -- kreativt verk
		Q7725634 = 'verk',  -- litterært verk
		Q571 = 'verk',      -- bok
		Q11424 = 'verk',    -- film
		Q482994 = 'verk',   -- album
		Q7366 = 'verk',     -- sang
		Q15416 = 'verk',    -- TV-program
		Q7889 = 'verk',     -- videospill
		Q207628 = 'verk',   -- musikalsk komposisjon

		-- Elementer uten P31 (reserveverdien i spørringen)
		Q35120 = 'annet',
	},

	-- Hvordan en dato-egenskap omtales. Ukjente egenskaper får egenskapens
	-- eget navn fra Wikidata.
	egenskaper = {
		P569 = 'ble født',
		P570 = 'døde',
		P571 = 'ble opprettet',
		P575 = 'ble oppdaget',
		P576 = 'ble avviklet',
		P580 = 'startet',
		P582 = 'ble avsluttet',
		P585 = 'fant sted',
		P577 = 'ble utgitt',
		P1191 = 'hadde premiere',
		P1619 = 'ble åpnet',
		P3999 = 'ble stengt',
		P606 = 'hadde sin første flyvning',
		P619 = 'ble skutt opp',
		P7588 = 'trådte i kraft',
	},

	-- Kvalifikatordatoer: «hovedegenskap:kvalifikator». Bare de som står her
	-- (og i en seksjon) vises. $verdi erstattes med utsagnets verdi.
	-- tillegg = andre kvalifikatorer som vises i parentes.
	-- symmetrisk = utsagnet finnes hos begge parter (vis bare én gang).
	-- orden = rekkefølge innenfor seksjonen.
	-- par (på startdatoen) = slå sammen med sluttdatoen «slutt» samme dag:
	--   etterfolger   = en annen hadde samme verdi før. Krever at P1365 (forrige)
	--                   eller P1366 (neste) er oppgitt på utsagnet.
	--   bytte         = samme element gikk fra én verdi ($fra) til en annen.
	--   fortsatte     = samme element, samme verdi (ny periode).
	--   bareDenneDagen = utsagnet både starter og slutter denne dagen.
	kvalifikatorer = {
		['P39:P580'] = { orden = 2, tekst = 'tiltrådte som $verdi',
			tillegg = { { egenskap = 'P1365', tekst = 'etterfulgte' } },
			par = { slutt = 'P39:P582', forrige = 'P1365', neste = 'P1366',
				etterfolger = { orden = 1, tekst = 'tok over for $forrige som $verdi' },
				bytte = { orden = 3, tekst = 'gikk fra $fra til $verdi' },
				fortsatte = { orden = 4, tekst = 'fortsatte som $verdi' },
				bareDenneDagen = { orden = 5, tekst = 'var $verdi bare denne dagen' } } },
		['P39:P582'] = { orden = 6, tekst = 'fratrådte som $verdi',
			tillegg = { { egenskap = 'P1366', tekst = 'etterfulgt av' } } },
		['P166:P585'] = { orden = 1, tekst = 'mottok $verdi',
			tillegg = { { egenskap = 'P1686', tekst = 'for' } } },
		['P1411:P585'] = { orden = 2, tekst = 'ble nominert til $verdi',
			tillegg = { { egenskap = 'P1686', tekst = 'for' } } },
		['P26:P580'] = { orden = 1, tekst = 'giftet seg med $verdi', symmetrisk = true },
		['P54:P580'] = { orden = 2, tekst = 'begynte i $verdi',
			par = { slutt = 'P54:P582', bytte = { orden = 2, tekst = 'gikk fra $fra til $verdi' } } },
		['P54:P582'] = { orden = 3, tekst = 'forlot $verdi' },
		['P108:P580'] = { orden = 4, tekst = 'begynte å arbeide for $verdi' },
		['P463:P580'] = { orden = 5, tekst = 'ble medlem av $verdi' },
		['P1448:P580'] = { orden = 6, tekst = 'fikk det offisielle navnet $verdi' },
		['P793:P585'] = { orden = 7, tekst = '– $verdi' },
	},

	-- Seksjoner i rekkefølge. Hvert element (med en bestemt egenskap) havner i
	-- den første seksjonen som passer. «nøkkel» er også navnet på parameteren
	-- for manuelt innhold, f.eks. {{Datoside|hendelser=* …}}.
	seksjoner = {
		{ ['nøkkel'] = 'hendelser', overskrift = 'Hendelser',
		  typer = { hendelse = true }, modul = 'hendelse' },
		{ ['nøkkel'] = 'fødsler', overskrift = 'Fødsler',
		  typer = { person = true }, egenskaper = { P569 = true }, modul = 'person' },
		{ ['nøkkel'] = 'dødsfall', overskrift = 'Dødsfall',
		  typer = { person = true }, egenskaper = { P570 = true }, modul = 'person' },
		{ ['nøkkel'] = 'tiltredelser', overskrift = 'Tiltredelser og fratredelser',
		  egenskaper = { ['P39:P580'] = true, ['P39:P582'] = true }, modul = 'kvalifikator' },
		{ ['nøkkel'] = 'priser', overskrift = 'Priser og utmerkelser',
		  egenskaper = { ['P166:P585'] = true, ['P1411:P585'] = true }, modul = 'kvalifikator' },
		{ ['nøkkel'] = 'opprettet', overskrift = 'Opprettet og avviklet',
		  typer = { organisasjon = true, sted = true }, modul = 'organisasjon' },
		{ ['nøkkel'] = 'verk', overskrift = 'Utgivelser og premierer',
		  typer = { verk = true }, modul = 'annet' },
		{ ['nøkkel'] = 'milepæler', overskrift = 'Andre milepæler',
		  egenskaper = { ['P26:P580'] = true, ['P54:P580'] = true, ['P54:P582'] = true,
		                 ['P108:P580'] = true, ['P463:P580'] = true, ['P1448:P580'] = true,
		                 ['P793:P585'] = true },
		  modul = 'kvalifikator' },
		{ ['nøkkel'] = 'annet', overskrift = 'Annet', modul = 'annet' },
	},

	-- Skjult samlekategori for alle datosider i artikkelnavnerommet (sett til nil for å utelate).
	hovedkategori = 'Datosider',

	-- Vedlikeholdskategorier (brukes bare i artikkelnavnerommet).
	kategorier = {
		utenBeskrivelse = 'Datosider med elementer uten beskrivelse',
		uklassifisert = 'Datosider med uklassifiserte elementer',
	},
}
