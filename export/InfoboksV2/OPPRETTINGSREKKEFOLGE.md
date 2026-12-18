# Slik prøver du `Modul:InfoboksV2` og `Modul:WikidataKjerne`

Bruk en egen testwiki. Sjekk om modulene finnes fra før, slik at du unngår å overskrive noe som er i bruk. Velg innholdsmodellen som står i siste kolonne.

## Prøv biografien om Edvard Munch
Opprett sidene for filene `01` til `16` i rekkefølgen nedenfor. Ta med filene som har en bokstav etter tallet. Kopier avsnittet om Munch fra `DEMO_SIDE.wikitext` til sandkassen din. Vil du også prøve forfattermalen med Henrik Ibsen, tar du med fil `17`.

| Steg | Lokal fil i denne mappen | Sidenavn på `no.wikipedia.org` | Innholdsmodell |
| ---: | :--- | :--- | :--- |
| 1 | `01_Modul_WikidataKjerne_data_i18n.json` | `Modul:WikidataKjerne/data/i18n.json` | `json` |
| 2 | `02_Modul_WikidataKjerne_data_kildescore.json` | `Modul:WikidataKjerne/data/kildescore.json` | `json` |
| 3 | `02a_Modul_WikidataKjerne_data_sprak.json` | `Modul:WikidataKjerne/data/sprak.json` | `json` |
| 4 | `02b_Modul_WikidataKjerne_oppslag.lua` | `Modul:WikidataKjerne/oppslag` | `Scribunto` |
| 5 | `02c_Modul_WikidataKjerne_egenskaper.lua` | `Modul:WikidataKjerne/egenskaper` | `Scribunto` |
| 6 | `02d_Modul_WikidataKjerne_sprak.lua` | `Modul:WikidataKjerne/sprak` | `Scribunto` |
| 7 | `02a_Modul_WikidataKjerne_snak.lua` | `Modul:WikidataKjerne/snak` | `Scribunto` |
| 8 | `03_Modul_WikidataKjerne.lua` | `Modul:WikidataKjerne` | `Scribunto` |
| 9 | `04_Modul_WikidataKjerne_dato.lua` | `Modul:WikidataKjerne/dato` | `Scribunto` |
| 10 | `05_Modul_WikidataKjerne_navn.lua` | `Modul:WikidataKjerne/navn` | `Scribunto` |
| 11 | `06_Modul_WikidataKjerne_kilde.lua` | `Modul:WikidataKjerne/kilde` | `Scribunto` |
| 12 | `06a_Modul_WikidataKjerne_tidsutvalg.lua` | `Modul:WikidataKjerne/tidsutvalg` | `Scribunto` |
| 13 | `07_Modul_WikidataKjerne_utvalg.lua` | `Modul:WikidataKjerne/utvalg` | `Scribunto` |
| 14 | `07b_Modul_WikidataKjerne_rodliste.lua` | `Modul:WikidataKjerne/rodliste` | `Scribunto` |
| 15 | `08_Modul_WikidataKjerne_formater.lua` | `Modul:WikidataKjerne/formater` | `Scribunto` |
| 16 | `09_Modul_WikidataKjerne_kategori.lua` | `Modul:WikidataKjerne/kategori` | `Scribunto` |
| 17 | `09a_Modul_WikidataKjerne_definisjon.lua` | `Modul:WikidataKjerne/definisjon` | `Scribunto` |
| 18 | `10_Modul_InfoboksV2_styles.css` | `Modul:InfoboksV2/styles.css` | `sanitized-css` |
| 19 | `11_Modul_InfoboksV2_liste.lua` | `Modul:InfoboksV2/liste` | `Scribunto` |
| 20 | `12_Modul_InfoboksV2_felles_filtre.lua` | `Modul:InfoboksV2/felles/filtre` | `Scribunto` |
| 21 | `13_Modul_InfoboksV2_felles_person.lua` | `Modul:InfoboksV2/felles/person` | `Scribunto` |
| 22 | `14_Modul_InfoboksV2_felles_sted.lua` | `Modul:InfoboksV2/felles/sted` | `Scribunto` |
| 23 | `15_Modul_InfoboksV2_biografi.lua` | `Modul:InfoboksV2/biografi` | `Scribunto` |
| 24 | `16_Modul_InfoboksV2_motor.lua` | `Modul:InfoboksV2/motor` | `Scribunto` |
| 25 | `17_Modul_InfoboksV2_forfatter.lua` | `Modul:InfoboksV2/forfatter` | `Scribunto` |
| 26 | `18_Modul_InfoboksV2_person_med_verv.lua` | `Modul:InfoboksV2/person_med_verv` | `Scribunto` |
| 27 | `19_Modul_InfoboksV2_norsk_kommune.lua` | `Modul:InfoboksV2/norsk_kommune` | `Scribunto` |
| 28 | `20_Modul_Befolkning.lua` | `Modul:Befolkning` | `Scribunto` |
| 29 | `21_Modul_Rodliste_Wikidata.lua` | `Modul:Rødliste/Wikidata` | `Scribunto` |

## Prøv med egne maler
* `Mal_InfoboksV2_biografi.wikitext` → `Mal:InfoboksV2 biografi`
* `Mal_InfoboksV2_forfatter.wikitext` → `Mal:InfoboksV2 forfatter`
* `Mal_InfoboksV2_person_med_verv.wikitext` → `Mal:InfoboksV2 person med verv`
* `Mal_InfoboksV2_norsk_kommune.wikitext` → `Mal:InfoboksV2 norsk kommune`
* `DEMO_SIDE.wikitext` → `Bruker:<ditt_navn>/infoboks-demo` *(tester alt direkte med `#invoke`)*

## Før du endrer en mal som er i bruk
1. Avtal med dem som vedlikeholder malene, hvordan dere skal prøve endringen og gå tilbake ved feil. Ta vare på revisjonsnumrene.
2. Sammenlign navn, innhold og innholdsmodell med modulene på wikien der malene skal brukes.
3. Test hver `Modul:InfoboksV2/…` med alle avhengigheter på en isolert wiki. Behold gamle moduler.
4. Følg [prøveplanen](../../docs/pilot.md) før du endrer en eksisterende mal.
