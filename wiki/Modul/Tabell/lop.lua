-- Modul:Tabell/løp
-- Resultatliste for individuelle løp (finale). Erstatter Modul:SportsResults/IndividueltLøp.
-- Bruk: {{#invoke:Tabell/motor|vis|løp}}

local DNF = { verdi = { kvalifikator = 'P793', velg = 'første treff' }, format = 'merke' }

return {
	beskrivelse = 'Resultatliste for individuelle løp, én rad per deltaker (P710).',
	formater = 'sport',
	rader = { egenskap = 'P710' },
	sorter = 'plass',
	tabell = { klasse = 'wikitable sortable', css = { ['text-align'] = 'center', ['font-size'] = '90%' } },
	radstil = { format = 'medaljefarge', kolonne = 'plass' },
	tom = 'Feil: Fant ingen «deltaker»-utsagn (P710) på Wikidata.',
	kolonner = {
		{ id = 'plass', overskrift = '#', verdi = { kvalifikator = 'P1352' }, format = 'plassering',
		  reserve = { verdi = DNF.verdi, format = 'merke', tekst = '–' } },
		{ id = 'nasjon', overskrift = 'Nasjon', verdi = { kvalifikator = 'P1268' }, format = 'nasjon', justering = 'venstre' },
		{ id = 'utøver', overskrift = 'Utøver', verdi = { hoved = true }, format = 'lenke', justering = 'venstre' },
		{ id = 'tid', overskrift = 'Tid', verdi = { kvalifikator = 'P2781' }, format = 'tid', reserve = DNF, klasse = 'wd-tall' },
		{ id = 'merknad', overskrift = 'Merknad', verdi = { kvalifikator = 'P1552', velg = 'alle' }, format = 'merke',
		  skille = ' ', kilder = true, merknader = true },
	},
}
