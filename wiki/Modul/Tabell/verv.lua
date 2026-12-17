-- Modul:Tabell/verv
-- Verv og stillinger (P39) for en person, nyeste først.
-- Bruk: {{#invoke:Tabell/motor|vis|verv}} på personens artikkel.

return {
	beskrivelse = 'Verv og stillinger (P39) for en person, med periode, forgjenger og etterfølger. Nyeste først.',
	rader = { egenskap = 'P39', rang = 'alle' },
	sorter = { kolonne = 'fra', synkende = true, tall = false },
	tabell = { klasse = 'wikitable sortable' },
	tom = 'Ingen verv registrert på Wikidata.',
	kolonner = {
		{ id = 'verv', overskrift = 'Verv', verdi = { hoved = true }, format = 'lenke' },
		{ id = 'fra', overskrift = 'Fra', verdi = { kvalifikator = 'P580' }, format = 'dato' },
		{ id = 'til', overskrift = 'Til', verdi = { kvalifikator = 'P582' }, format = 'dato' },
		{ id = 'for', overskrift = 'For', verdi = { kvalifikator = { 'P768', 'P5054', 'P2389' } }, format = 'lenke' },
		{ id = 'forgjenger', overskrift = 'Forgjenger', verdi = { kvalifikator = 'P1365' }, format = 'lenke' },
		{ id = 'etterfølger', overskrift = 'Etterfølger', verdi = { kvalifikator = 'P1366' }, format = 'lenke' },
		{ id = 'kilde', overskrift = 'Kilde', kilder = true },
	},
}
