-- Modul:InfoboksV2/person_med_verv
-- Arver biografi og erstatter enkeltembete med strukturerte P39 / vervN-blokker.
local person = require('Modul:InfoboksV2/felles/person')

return {
	arver = 'biografi',
	klasse = 'biografi person-med-verv',
	malNavn = 'Infoboks person med verv',
	fjern = { 'embete' },
	leggTil = {
		{
			etter = 'beskjeftigelse',
			rader = {
				{ id = 'verv_seksjon', overskrift = 'Politiske verv', kunForNeste = true },
				person.vervBlokker(),
			},
		},
	},
}
