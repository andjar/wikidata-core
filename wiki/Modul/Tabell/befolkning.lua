-- Modul:Tabell/befolkning
-- Folketall over tid (P1082) for et sted, eldste først. Tall for deler av stedet (P518) tas ikke med.
-- Bruk: {{#invoke:Tabell/motor|vis|befolkning}}

local total = require('Modul:WikidataKjerne/egenskaper').felt('befolkning').wikidata
return {
	beskrivelse = 'Folketall over tid (P1082 med tidspunkt P585), eldste først, uten tall for delområder (P518).',
	rader = { egenskap = total.property, rang = 'alle', utenKvalifikator = total.utenKvalifikator },
	sorter = { kolonne = 'tidspunkt', tall = false },
	tabell = { klasse = 'wikitable sortable', css = { ['text-align'] = 'right' } },
	tom = 'Ingen folketall registrert på Wikidata.',
	kolonner = {
		{ id = 'tidspunkt', overskrift = 'Tidspunkt', verdi = { kvalifikator = 'P585' }, format = 'dato' },
		{ id = 'folketall', overskrift = 'Folketall', verdi = { hoved = true }, format = 'tall' },
		{ id = 'kilde', overskrift = 'Kilde', kilder = true },
	},
}
