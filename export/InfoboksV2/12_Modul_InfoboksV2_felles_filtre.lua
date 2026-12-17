-- Modul:InfoboksV2/felles/filtre
-- Delte filterkonstanter for alle infobokser.
return {
	norge = { 'Q20', 'Q98059339', 'Q25231', 'Q14056' }, -- Norge, fastlandet, Svalbard, Jan Mayen
	norskRodlisteOmraade = { 'Q98059339', 'Q25231' },    -- fastlandet først, deretter Svalbard
	norskRodliste = {
		P1001 = { 'Q98059339', 'Q25231' },
		P3680 = { via = 'P629', er = 'Q3237455' },
	},
	gjeldende = { P582 = false },                        -- mangler sluttdato
	bokmaal = { ['språk'] = { 'nb', 'no' } },
}
