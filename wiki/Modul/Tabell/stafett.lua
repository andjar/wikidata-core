-- Modul:Tabell/stafett
-- Resultatliste for stafetter. Erstatter Modul:SportsResults/Lagstafett.
-- Bruk: {{#invoke:Tabell/motor|vis|stafett}}

return {
	beskrivelse = 'Resultatliste for stafetter, én rad per lag (P1923) med utøverne i kvalifikatoren P527.',
	formater = 'sport',
	rader = { egenskap = 'P1923' },
	sorter = 'plass',
	tabell = { klasse = 'wikitable sortable', css = { ['text-align'] = 'center' } },
	radstil = { format = 'medaljefarge', kolonne = 'plass' },
	tom = 'Feil: Fant ingen data.',
	kolonner = {
		{ id = 'plass', overskrift = '#', verdi = { kvalifikator = 'P1352' }, format = 'plassering' },
		{ id = 'bane', overskrift = 'Bane', verdi = { kvalifikator = 'P1545' }, format = 'tekst' },
		{ id = 'nasjon', overskrift = 'Nasjon', verdi = { hoved = true }, format = 'nasjon', justering = 'venstre' },
		{ id = 'utøvere', overskrift = 'Utøvere', verdi = { kvalifikator = 'P527', velg = 'alle' }, format = 'lenke',
		  skille = '<br>', justering = 'venstre' },
		{ id = 'tid', overskrift = 'Tid', verdi = { kvalifikator = 'P2781' }, format = 'tid', klasse = 'wd-tall' },
		{ id = 'merknad', overskrift = 'Merknad', verdi = { kvalifikator = 'P1552', velg = 'alle' }, format = 'merke',
		  skille = ' ', kilder = true, merknader = true },
	},
}
