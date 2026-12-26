-- Modul:Infoboks/biografi
-- Deklarativ radkonfigurasjon for Mal:Infoboks biografi (rene data, ingen closures).
local person = require('Modul:Infoboks/felles/person')

return {
	klasse = 'biografi',
	malNavn = 'Infoboks biografi',
	-- blpKrevKilde = true kan aktiveres her når det er oppnådd konsensus på no.wikipedia.org.
	bilde = {
		param = { 'bilde', 'bilde_av' },
		property = 'P18',
		tekst = { 'bildetekst', 'undertekst' },
		bredde = { 'bildestørrelse', 'størrelse' },
	},
	rader = {
		person.fodt(),
		person.dod(),
		{
			id = 'statsborgerskap',
			label = 'Statsborgerskap',
			param = { 'statsborgerskap', 'nasjonalitet' },
			wikidata = { property = 'P27', velg = 'alle', format = 'lenke', kilde = 'vis', liste = { unik = true, vis = 5 } },
		},
		{
			id = 'beskjeftigelse',
			label = 'Beskjeftigelse',
			param = { 'beskjeftigelse', 'yrke' },
			wikidata = {
				property = 'P106',
				velg = 'alle',
				format = 'lenke',
				kilde = 'vis',
				liste = { unik = true, foretrukketForst = true, vis = 5 },
			},
		},
		{
			id = 'embete',
			label = 'Embete',
			param = { 'embete' },
			wikidata = {
				property = 'P39',
				velg = 'alle',
				format = 'lenke med periode',
				kilde = 'vis',
				liste = { unik = true, sorter = 'nyeste', foretrukketForst = true, vis = 5 },
			},
			kategori = {
				regel = 'embete',
				kategoriEgenskap = { 'P6365', 'P910' },
				bareFor = { 'Q9045502' },
			},
		},
		{
			id = 'akademisk_grad',
			label = 'Akademisk grad',
			param = { 'akademisk grad' },
			wikidata = { property = 'P512', velg = 'alle', format = 'lenke med periode', kilde = 'vis', liste = { unik = true, vis = 5 } },
		},
		{
			id = 'utdannet_ved',
			label = 'Utdannet ved',
			param = { 'utdannet ved' },
			wikidata = {
				property = 'P69',
				velg = 'alle',
				format = 'lenke',
				navnPaa = { 'utsagn' },
				kilde = 'vis',
				liste = { unik = true, vis = 5 },
			},
			kategori = {
				regel = 'almaMater',
				kategoriEgenskap = 'P3876',
			},
		},
		{
			id = 'utdannelse',
			label = 'Utdannelse',
			param = { 'utdannelse', 'utdanning' },
		},
		{
			id = 'ektefelle',
			label = 'Ektefelle',
			flertall = 'Ektefeller',
			param = { 'ektefelle' },
			wikidata = {
				property = 'P26',
				velg = 'alle',
				format = 'lenke med periode',
				kilde = 'vis',
				liste = { unik = true, vis = 5 },
			},
		},
		{
			id = 'far',
			label = 'Far',
			param = { 'far' },
			wikidata = { property = 'P22', velg = 'beste', format = 'lenke', kilde = 'vis' },
		},
		{
			id = 'mor',
			label = 'Mor',
			param = { 'mor' },
			wikidata = { property = 'P25', velg = 'beste', format = 'lenke', kilde = 'vis' },
		},
		{
			id = 'soesken',
			label = 'Søsken',
			param = { 'søsken' },
			wikidata = {
				property = 'P3373',
				velg = 'alle',
				format = 'lenke',
				kilde = 'vis',
				liste = { unik = true, vis = 5 },
			},
		},
		{
			id = 'barn',
			label = 'Barn',
			param = { 'barn' },
			wikidata = {
				property = 'P40',
				velg = 'alle',
				format = 'lenke',
				kilde = 'vis',
				liste = { unik = true, vis = 5 },
			},
		},
		{
			id = 'parti',
			label = 'Parti',
			param = { 'parti', 'politisk parti' },
			wikidata = {
				property = 'P102',
				velg = 'alle',
				format = 'lenke med periode',
				kilde = 'vis',
				liste = { unik = true, sorter = 'nyeste', vis = 5 },
			},
			kategori = {
				regel = 'parti',
				kategoriEgenskap = 'P6365',
			},
		},
		{
			id = 'gravlagt',
			label = 'Gravlagt',
			param = { 'gravlagt' },
			wikidata = {
				property = 'P119',
				velg = 'beste',
				format = 'lenke',
				navnPaa = { 'utsagn', 'P570' },
				kilde = 'vis',
			},
		},
		{
			id = 'medlem_av',
			label = 'Medlem av',
			param = { 'medlem', 'medlem av' },
			wikidata = {
				property = 'P463',
				velg = 'alle',
				format = 'lenke med periode',
				kilde = 'vis',
				liste = { unik = true, vis = 5 },
			},
		},
		{
			id = 'utmerkelser',
			label = 'Utmerkelser',
			param = { 'utmerkelser', 'utmerkelse' },
			wikidata = {
				property = 'P166',
				velg = 'alle',
				format = 'lenke med år',
				kilde = 'vis',
				liste = { unik = true, sorter = 'nyeste', foretrukketForst = true, vis = 5 },
			},
		},
		{
			id = 'nettsted',
			label = 'Nettsted',
			param = { 'nettsted', 'Nettsted', 'hjemmeside' },
			wikidata = { property = 'P856', velg = 'beste', format = 'url', kilde = 'skjul' },
		},
		person.slutt(),
	},
}
