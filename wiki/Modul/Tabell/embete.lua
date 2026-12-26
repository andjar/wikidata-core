-- Modul:Tabell/embete
-- Generell tabell for innehavere av et embete eller verv (P39).
-- Bruk: {{#invoke:Tabell/motor|vis|embete|qid=Q2334076}} (eller med |elementer= / |data=)
-- Parametre: qid=, data=, elementer=, merknader=, rediger=nei, tittel=nei

return {
	beskrivelse = 'Innehavere av et embete (P39): én rad per periode (påfølgende perioder for samme person slås sammen), '
		.. 'med valgfri parti-, regjerings-, valgkrets- og merknadskolonne.',
	formater = 'embete',
	feilElement = '<span class="error">Embetsliste: fant ikke Wikidata-elementet. Bruk parameteren qid=.</span>',
	rader = { egenskap = 'P39', rang = 'alle', kilde = 'dataside', behandle = 'perioder' },
	sorter = { kvalifikator = 'P580', tall = false },
	tabell = { klasse = 'wikitable embetsliste', overskrifter = true },
	tittel = { tekst = 'Innehavere av $1', format = 'enhetsnavn' },
	fotnote = 'Kilde: [[d:$1|Wikidata]].',
	kolonner = {
		{ id = 'bilde', overskrift = 'Bilde', verdi = { element = true, egenskap = 'P18' }, format = 'bilde',
		  storrelse = '50x60px', skjulTom = true, css = { ['text-align'] = 'center' } },
		{ id = 'periode', overskrift = 'Periode', verdi = { felt = 'periode' }, klasse = 'wd-periode',
		  css = { ['text-align'] = 'center' } },
		{ id = 'navn', overskrift = 'Navn', verdi = { element = true }, format = 'lenke', rediger = true,
		  tillegg = { verdi = { element = true }, format = 'livsdata', mellom = '<br>' } },
		{ id = 'parti', overskrift = 'Parti', verdi = { felt = 'parti' }, skjulTom = true },
		{ id = 'regjering', overskrift = 'Regjering', verdi = { kvalifikator = 'P5054' }, format = 'lenke', skjulTom = true },
		{ id = 'valgkrets', overskrift = 'Valgkrets', verdi = { kvalifikator = 'P768' }, format = 'lenke', skjulTom = true },
		{ id = 'merknad', overskrift = 'Merknad', verdi = { felt = 'merknad' }, skjulTom = true, klasse = 'wd-merknad-celle' },
		{ id = 'kilde', overskrift = 'Kilde', kilder = true },
	},
}
