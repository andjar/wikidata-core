-- Modul:Tabell/heat
-- Felles grunnlag for heat-tabeller: én tabell per del (P527) av øvelsen, uten medaljer.
-- Brukes via Modul:Tabell/semifinaler og Modul:Tabell/innledende_heat, som bare velger klassen.

return {
	beskrivelse = 'Én tabell per heat (del av øvelsen, P527), én rad per deltaker (P710).',
	formater = 'sport',
	deltabeller = { egenskap = 'P527', tittel = "'''$1'''" },
	rader = { egenskap = 'P710' },
	sorter = 'plass',
	tabell = { klasse = 'wikitable sortable', css = { ['font-size'] = '90%' } },
	kolonner = {
		{ id = 'plass', overskrift = '#', verdi = { kvalifikator = 'P1352' }, format = 'tall', justering = 'midt' },
		{ id = 'nasjon', overskrift = 'Nasjon', verdi = { kvalifikator = 'P1268' }, format = 'nasjon' },
		{ id = 'utøver', overskrift = 'Utøver', verdi = { hoved = true }, format = 'lenke' },
		{ id = 'resultat', overskrift = 'Resultat', verdi = { kvalifikator = { 'P2043', 'P2781' } }, format = 'måling',
		  reserve = { verdi = { kvalifikator = 'P793', velg = 'første treff' }, format = 'merke' },
		  tillegg = { verdi = { kvalifikator = 'P1552', velg = 'alle' }, format = 'merke', skille = ' ' },
		  klasse = 'wd-tall' },
		{ id = 'kilde', overskrift = 'Merknad', kilder = true, merknader = true },
	},
}
