-- Modul:Tabell/teknisk
-- Resultatliste for tekniske øvelser med forsøk (kast, hopp i lengde). Erstatter Modul:SportsResults/Lengde.
-- Forsøkene er deler (P527) av øvelsen. Bare deler med «Attempt #N» i etiketten blir forsøkskolonner;
-- kvalifiseringsgrupper og andre deler holdes utenfor.
-- Bruk: {{#invoke:Tabell/motor|vis|teknisk}}

local HENDELSE = { verdi = { kvalifikator = 'P793', velg = 'første treff' }, format = 'merke' }

return {
	beskrivelse = 'Resultatliste for tekniske øvelser, én rad per deltaker (P710) og én kolonne per forsøk.',
	formater = 'sport',
	rader = { egenskap = 'P710' },
	sorter = 'plass',
	tabell = { klasse = 'wikitable sortable', css = { ['text-align'] = 'center', ['font-size'] = '90%' } },
	radstil = { format = 'medaljefarge', kolonne = 'plass' },
	tom = 'Feil: Fant ingen «deltaker»-utsagn (P710) på Wikidata.',
	kolonner = {
		{ id = 'plass', overskrift = '#', verdi = { kvalifikator = 'P1352' }, format = 'plassering',
		  reserve = { verdi = HENDELSE.verdi, format = 'merke', tekst = '–' } },
		{ id = 'nasjon', overskrift = 'Nasjon', verdi = { kvalifikator = 'P1268' }, format = 'nasjon', justering = 'venstre' },
		{ id = 'utøver', overskrift = 'Utøver', verdi = { hoved = true }, format = 'lenke', justering = 'venstre' },
		{ id = 'forsøk', overskrift = '$1', verdi = { kvalifikator = 'P2043' }, format = 'lengde', tom = '–',
		  dynamisk = { deler = { egenskap = 'P527', etikett = '[Aa]ttempt #(%d+)' }, rader = 'P710' } },
		{ id = 'resultat', overskrift = 'Resultat', verdi = { kvalifikator = 'P2043' }, format = 'lengde', fet = true,
		  reserve = HENDELSE, klasse = 'wd-tall' },
		{ id = 'merknad', overskrift = 'Merknad', verdi = { kvalifikator = 'P1552', velg = 'alle' }, format = 'merke',
		  skille = ' ', kilder = true, merknader = true },
	},
}
