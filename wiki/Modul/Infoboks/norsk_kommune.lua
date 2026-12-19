-- Modul:Infoboks/norsk_kommune
-- Deklarativ radkonfigurasjon for Mal:Infoboks norsk kommune.
-- Bruker samme funksjon som {{Befolkning}} for å velge folketall og fotnote.
local filtre = require('Modul:Infoboks/felles/filtre')
local sted = require('Modul:Infoboks/felles/sted')

return {
	klasse = 'geografi norsk-kommune',
	malNavn = 'Infoboks norsk kommune',
	bilde = {
		param = { 'bilde' },
		property = 'P18',
		tekst = { 'bildetekst' },
		bredde = { 'bildestørrelse' },
	},
	-- Koordinater fra Wikidata (P625) og et interaktivt kart. «kart» kan også være en egen kartfil.
	kart = { standardZoom = 8 },
	ignorerParametre = {
		'altkart', 'våpenbredde',
		'kommunefugl', 'kommunestein', 'areal_land', 'areal_ferskvann',
	},
	rader = {
		sted.offisieltNavn(),
		{
			id = 'kommunenummer',
			label = 'Kommunenummer',
			param = { 'nummer', 'kommunenummer' },
			wikidata = { property = 'P2504', velg = 'beste', format = 'etikett', kilde = 'skjul' },
		},
		{
			id = 'fylke',
			label = 'Fylke',
			param = { 'fylke' },
			wikidata = { property = 'P131', hvor = filtre.gjeldende, velg = 'beste', format = 'lenke', kilde = 'vis' },
		},
		sted.admSenter(),
		sted.grunnlagt(),
		sted.ordforer(),
		sted.varaordforer(),
		sted.byraadsleder(),
		{
			id = 'byraadspartier',
			label = 'Byrådspartier',
			param = { 'byrådspartier' },
		},
		sted.folketall(),
		{
			id = 'innbyggernavn',
			label = 'Innbyggernavn',
			param = { 'innbyggernavn' },
		},
		sted.areal(),
		sted.hoyesteTopp(),
		{
			id = 'maalform',
			label = 'Målform',
			param = { 'målform' },
		},
		{
			id = 'kommuneblomst',
			label = 'Kommuneblomst',
			param = { 'kommuneblomst' },
		},
		sted.nettsted(),
		sted.vaapen(),
	},
}
