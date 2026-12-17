# Opprettingsrekkefølge på no.wikipedia.org (`Modul:InfoboksV2` + `Modul:WikidataKjerne`)

Alle sider nedenfor kan opprettes trygt i produksjon uten å påvirke eksisterende maler. MediaWiki setter automatisk riktig innholdsmodell (`json` for `.json`, `sanitized-css` for `.css` og `Scribunto` for Lua-moduler).

## Rask start: Minimum for biografi-demo (18 moduler)
Vil du først teste *Edvard Munch*-eksempelet (`biografi`), opprett filene `01`–`16` (med `02a` og `09a`) i rekkefølge (legg til `17` hvis du også vil teste *Henrik Ibsen* med `forfatter`), og lim inn seksjonen fra `DEMO_SIDE.wikitext` i en brukersandkasse (f.eks. `Bruker:<ditt_navn>/infoboks-demo`):

| Steg | Lokal fil i denne mappen | Sidenavn på `no.wikipedia.org` | Innholdsmodell |
| ---: | :--- | :--- | :--- |
| 1 | `01_Modul_WikidataKjerne_data_i18n.json` | `Modul:WikidataKjerne/data/i18n.json` | `json` |
| 2 | `02_Modul_WikidataKjerne_data_kildescore.json` | `Modul:WikidataKjerne/data/kildescore.json` | `json` |
| 3 | `02a_Modul_WikidataKjerne_snak.lua` | `Modul:WikidataKjerne/snak` | `Scribunto` |
| 4 | `03_Modul_WikidataKjerne.lua` | `Modul:WikidataKjerne` | `Scribunto` |
| 5 | `04_Modul_WikidataKjerne_dato.lua` | `Modul:WikidataKjerne/dato` | `Scribunto` |
| 6 | `05_Modul_WikidataKjerne_navn.lua` | `Modul:WikidataKjerne/navn` | `Scribunto` |
| 7 | `06_Modul_WikidataKjerne_kilde.lua` | `Modul:WikidataKjerne/kilde` | `Scribunto` |
| 8 | `07_Modul_WikidataKjerne_utvalg.lua` | `Modul:WikidataKjerne/utvalg` | `Scribunto` |
| 9 | `08_Modul_WikidataKjerne_formater.lua` | `Modul:WikidataKjerne/formater` | `Scribunto` |
| 10 | `09_Modul_WikidataKjerne_kategori.lua` | `Modul:WikidataKjerne/kategori` | `Scribunto` |
| 11 | `09a_Modul_WikidataKjerne_definisjon.lua` | `Modul:WikidataKjerne/definisjon` | `Scribunto` |
| 12 | `10_Modul_InfoboksV2_styles.css` | `Modul:InfoboksV2/styles.css` | `sanitized-css` |
| 13 | `11_Modul_InfoboksV2_liste.lua` | `Modul:InfoboksV2/liste` | `Scribunto` |
| 14 | `12_Modul_InfoboksV2_felles_filtre.lua` | `Modul:InfoboksV2/felles/filtre` | `Scribunto` |
| 15 | `13_Modul_InfoboksV2_felles_person.lua` | `Modul:InfoboksV2/felles/person` | `Scribunto` |
| 16 | `14_Modul_InfoboksV2_felles_sted.lua` | `Modul:InfoboksV2/felles/sted` | `Scribunto` |
| 17 | `15_Modul_InfoboksV2_biografi.lua` | `Modul:InfoboksV2/biografi` | `Scribunto` |
| 18 | `16_Modul_InfoboksV2_motor.lua` | `Modul:InfoboksV2/motor` | `Scribunto` |
| 19 | `17_Modul_InfoboksV2_forfatter.lua` | `Modul:InfoboksV2/forfatter` | `Scribunto` |
| 20 | `18_Modul_InfoboksV2_person_med_verv.lua` | `Modul:InfoboksV2/person_med_verv` | `Scribunto` |
| 21 | `19_Modul_InfoboksV2_norsk_kommune.lua` | `Modul:InfoboksV2/norsk_kommune` | `Scribunto` |
| 22 | `20_Modul_Befolkning.lua` | `Modul:Befolkning` | `Scribunto` |
| 23 | `21_Modul_Rodliste_Wikidata.lua` | `Modul:Rødliste/Wikidata` | `Scribunto` |

## Valgfrie testmaler (kun hvis du vil bruke `{{...}}` i tillegg til `#invoke`)
* `Mal_InfoboksV2_biografi.wikitext` → `Mal:InfoboksV2 biografi`
* `Mal_InfoboksV2_forfatter.wikitext` → `Mal:InfoboksV2 forfatter`
* `Mal_InfoboksV2_person_med_verv.wikitext` → `Mal:InfoboksV2 person med verv`
* `Mal_InfoboksV2_norsk_kommune.wikitext` → `Mal:InfoboksV2 norsk kommune`
* `DEMO_SIDE.wikitext` → `Bruker:<ditt_navn>/infoboks-demo` *(tester alt direkte med `#invoke`)*

## Slik flyttes demoen til produksjon senere
1. `Modul:WikidataKjerne/*`, `Modul:Befolkning` og `Modul:Rødliste/Wikidata` bruker allerede sine endelige navn – de trenger **ikke** flyttes.
2. Slett eller arkiver dagens ubrukte `Modul:Infoboks` og `Modul:Infoboks/sandkasse` på `nowiki`.
3. Flytt hver side fra `Modul:InfoboksV2/...` til `Modul:Infoboks/...`.
4. Søk og erstatt `'Modul:InfoboksV2/` og `"Modul:InfoboksV2/` tilbake til `'Modul:Infoboks/` i de flyttede `Modul:Infoboks/*`-sidene samt `Modul:Rødliste/Wikidata`.
5. Oppdater eksisterende `Mal:Infoboks ...` én etter én bak sine vanlige navn.
