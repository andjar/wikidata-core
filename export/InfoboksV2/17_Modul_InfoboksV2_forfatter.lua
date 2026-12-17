-- Modul:InfoboksV2/forfatter
-- Arver biografi på ett nivå og legger til forfatterfelt etter beskjeftigelse.
return {
	arver = 'biografi',
	klasse = 'biografi forfatter',
	malNavn = 'Infoboks forfatter',
	fjern = { 'embete' },
	leggTil = {
		{
			etter = 'beskjeftigelse',
			rader = {
				{
					id = 'spraak',
					label = 'Språk',
					param = { 'språk' },
					wikidata = { property = 'P6886', velg = 'alle', format = 'lenke', kilde = 'vis', liste = { unik = true, vis = 5 } },
				},
				{
					id = 'sjanger',
					label = 'Sjanger',
					param = { 'sjanger' },
					wikidata = { property = 'P136', velg = 'alle', format = 'lenke', kilde = 'vis', liste = { unik = true, vis = 5 } },
				},
				{
					id = 'debut',
					label = 'Debut',
					param = { 'debut' },
				},
				{
					id = 'verk',
					label = 'Viktige verk',
					param = { 'verk', 'viktige verk' },
					wikidata = {
						property = 'P800',
						velg = 'alle',
						format = 'lenke med år',
						kilde = 'vis',
						liste = { unik = true, sorter = 'eldste', foretrukketForst = true, vis = 5 },
					},
				},
			},
		},
	},
	endre = {
		utmerkelser = { label = 'Litterære priser' },
	},
}
