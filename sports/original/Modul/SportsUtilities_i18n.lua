-- Target page: Modul:SportsUtilities/i18n
--
-- To add a new wiki's language: copy the ['nb'] block, rename the key to
-- that wiki's content language code, and translate the values. Keep the
-- keys (left-hand side) unchanged.

local i18n = {}

i18n['nb'] = {
    header_rank     = '#',
    header_lane     = 'Bane',
    header_nation   = 'Nasjon',
    header_athlete  = 'Utøver',
    header_athletes = 'Utøvere',
    header_time     = 'Tid',
	header_result   = 'Resultat',
    header_note     = 'Merknad',
	header_medal    = 'Medalje',
	header_date     = 'Dato',
	header_ref      = 'Merknad',
	header_event    = 'Øvelse',
	header_gold     = 'Gull',
	header_silver   = 'Sølv',
	header_bronze   = 'Bronse',
	
	link_details    = 'Detaljer',
    ref_default_source = 'Offisiell resultatliste',
    ref_unknown_source  = 'Kilde',
    error_no_entity        = 'Feil: Fant ingen Wikidata-objekt.',
    error_no_participants  = 'Feil: Fant ingen «deltaker»-utsagn (P710) på Wikidata.',
    error_no_teams         = 'Feil: Fant ingen data.',

    badge_world_record_code           = 'VR',
    badge_championship_record_code    = 'CR',
    badge_european_record_code        = 'ER',
    badge_national_record_code        = 'NR',
    badge_season_best_code            = 'SB',
    badge_world_lead_code             = 'WL',
    badge_european_lead_code          = 'EL',
    badge_personal_best_code          = 'PB',
    badge_dnf_code                    = 'DNF',
    badge_dns_code                    = 'DNS',
    badge_dsq_code                    = 'DSQ',
}

i18n['en'] = {
    header_rank     = '#',
    header_lane     = 'Lane',
    header_nation   = 'Nation',
    header_athlete  = 'Athlete',
    header_athletes = 'Athletes',
    header_time     = 'Time',
	header_result   = 'Result',
    header_note     = 'Note',
	header_medal    = 'Medal',
	header_date     = 'Date',
	header_ref      = 'Note',
	header_event    = 'Event',

    ref_default_source  = 'Official results',
    ref_unknown_source  = 'Source',

    error_no_entity        = 'Error: No Wikidata entity found.',
    error_no_participants  = 'Error: No "participant" (P710) statements found on Wikidata.',
    error_no_teams         = 'Error: No data found.',

    badge_world_record_code           = 'WR',
    badge_championship_record_code    = 'CR',
    badge_european_record_code        = 'ER',
    badge_national_record_code        = 'NR',
    badge_season_best_code            = 'SB',
    badge_world_lead_code             = 'WL',
    badge_european_lead_code          = 'EL',
    badge_personal_best_code          = 'PB',
    badge_dnf_code                    = 'DNF',
    badge_dns_code                    = 'DNS',
    badge_dsq_code                    = 'DSQ',
}

return i18n