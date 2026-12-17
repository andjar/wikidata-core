# Opprettingsrekkefølge på no.wikipedia.org (`Modul:InfoboksV2` + `Modul:WikidataKjerne`)

Kontroller alle målsider og avhengigheter før kopiering. Delte moduler kan være i bruk. Bruk en isolert testwiki først og kontroller innholdsmodellen (`json` for `.json`, `sanitized-css` for `.css` og `Scribunto` for Lua-moduler).

## Rask start: Minimum for biografi-demo
Vil du først teste *Edvard Munch*-eksempelet (`biografi`), opprett filene `01`–`16` (med alle bokstavsteg) i rekkefølge (legg til `17` hvis du også vil teste *Henrik Ibsen* med `forfatter`), og lim inn seksjonen fra `DEMO_SIDE.wikitext` i en brukersandkasse (f.eks. `Bruker:<ditt_navn>/infoboks-demo`):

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
| 12 | `07_Modul_WikidataKjerne_utvalg.lua` | `Modul:WikidataKjerne/utvalg` | `Scribunto` |
| 13 | `07b_Modul_WikidataKjerne_rodliste.lua` | `Modul:WikidataKjerne/rodliste` | `Scribunto` |
| 14 | `08_Modul_WikidataKjerne_formater.lua` | `Modul:WikidataKjerne/formater` | `Scribunto` |
| 15 | `09_Modul_WikidataKjerne_kategori.lua` | `Modul:WikidataKjerne/kategori` | `Scribunto` |
| 16 | `09a_Modul_WikidataKjerne_definisjon.lua` | `Modul:WikidataKjerne/definisjon` | `Scribunto` |
| 17 | `10_Modul_InfoboksV2_styles.css` | `Modul:InfoboksV2/styles.css` | `sanitized-css` |
| 18 | `11_Modul_InfoboksV2_liste.lua` | `Modul:InfoboksV2/liste` | `Scribunto` |
| 19 | `12_Modul_InfoboksV2_felles_filtre.lua` | `Modul:InfoboksV2/felles/filtre` | `Scribunto` |
| 20 | `13_Modul_InfoboksV2_felles_person.lua` | `Modul:InfoboksV2/felles/person` | `Scribunto` |
| 21 | `14_Modul_InfoboksV2_felles_sted.lua` | `Modul:InfoboksV2/felles/sted` | `Scribunto` |
| 22 | `15_Modul_InfoboksV2_biografi.lua` | `Modul:InfoboksV2/biografi` | `Scribunto` |
| 23 | `16_Modul_InfoboksV2_motor.lua` | `Modul:InfoboksV2/motor` | `Scribunto` |
| 24 | `17_Modul_InfoboksV2_forfatter.lua` | `Modul:InfoboksV2/forfatter` | `Scribunto` |
| 25 | `18_Modul_InfoboksV2_person_med_verv.lua` | `Modul:InfoboksV2/person_med_verv` | `Scribunto` |
| 26 | `19_Modul_InfoboksV2_norsk_kommune.lua` | `Modul:InfoboksV2/norsk_kommune` | `Scribunto` |
| 27 | `20_Modul_Befolkning.lua` | `Modul:Befolkning` | `Scribunto` |
| 28 | `21_Modul_Rodliste_Wikidata.lua` | `Modul:Rødliste/Wikidata` | `Scribunto` |

## Valgfrie testmaler (kun hvis du vil bruke `{{...}}` i tillegg til `#invoke`)
* `Mal_InfoboksV2_biografi.wikitext` → `Mal:InfoboksV2 biografi`
* `Mal_InfoboksV2_forfatter.wikitext` → `Mal:InfoboksV2 forfatter`
* `Mal_InfoboksV2_person_med_verv.wikitext` → `Mal:InfoboksV2 person med verv`
* `Mal_InfoboksV2_norsk_kommune.wikitext` → `Mal:InfoboksV2 norsk kommune`
* `DEMO_SIDE.wikitext` → `Bruker:<ditt_navn>/infoboks-demo` *(tester alt direkte med `#invoke`)*

## Slik flyttes demoen til produksjon senere
1. Avtal prøve og tilbakeføring med malvedlikeholderne. Lagre gjeldende revisjons-ID-er.
2. Sammenlign alle delte moduler og navn med målwikien. Kontroller innholdsmodellene.
3. Test hver `Modul:InfoboksV2/…` med alle avhengigheter på en isolert wiki. Behold gamle moduler.
4. Følg docs/pilot.md før eventuell endring av et eksisterende malkall.
