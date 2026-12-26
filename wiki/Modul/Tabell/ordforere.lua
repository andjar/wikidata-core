-- Modul:Tabell/ordførere
-- Ordførere i en kommune, fra personenes P39-utsagn. Erstatter Modul:Ordførerliste.
-- Personene står på en dataside som ListeriaBot vedlikeholder: helst den felles Wikidataindeks-siden
-- Mal:Wikidataindeks/v1/P39/klasse/Q87008012 (vervet finnes via kommunens P1313), ellers Mal:Ordførerliste/data.
-- Bruk: {{#invoke:Tabell/motor|vis|ordførere}} eller {{#invoke:Tabell/motor|vis|ordførere|kommune=Q…}}
-- Parametre: kommune=, data= (annen dataside), merknader=, rediger=nei, tittel=nei

return {
	beskrivelse = 'Ordførere i en kommune: én rad per periode (påfølgende perioder for samme person slås sammen), '
		.. 'med hull i rekken, kommunens opprettelse og opphør som merknadsrader.',
	formater = 'embete',
	parametre = { element = 'kommune' },
	feilElement = '<span class="error">Ordførerliste: fant ikke kommunens Wikidata-element. Bruk parameteren kommune=.</span>',
	rader = {
		egenskap = 'P39', rang = 'alle', kilde = 'dataside', behandle = 'perioder',
		vervEgenskap = 'P1313', standardDataside = 'Mal:Ordførerliste/data', enhetsformat = 'kommunenavn',
	},
	sorter = { kvalifikator = 'P580', tall = false },
	tabell = { klasse = 'wikitable ordforerliste', overskrifter = false },
	tittel = { tekst = 'Ordførere i $1', format = 'kommunenavn' },
	fotnote = 'Kilde: [[d:$1|Wikidata]].',
	kolonner = {
		{ id = 'bilde', overskrift = 'Bilde', verdi = { element = true, egenskap = 'P18' }, format = 'bilde',
		  storrelse = '50x60px', skjulTom = true, css = { ['text-align'] = 'center' } },
		{ id = 'periode', overskrift = 'Periode', verdi = { felt = 'periode' }, klasse = 'wd-periode',
		  css = { ['text-align'] = 'center', ['white-space'] = 'nowrap', ['font-size'] = '125%' } },
		{ id = 'navn', overskrift = 'Navn', verdi = { element = true }, format = 'lenke', rediger = true,
		  tillegg = { verdi = { element = true }, format = 'livsdata', mellom = '<br>' },
		  css = { ['text-align'] = 'center', ['font-size'] = '125%' } },
		{ id = 'parti', overskrift = 'Parti', verdi = { felt = 'parti' } },
		{ id = 'merknad', overskrift = 'Merknad', verdi = { felt = 'merknad' }, skjulTom = true, klasse = 'wd-merknad-celle' },
	},
}
