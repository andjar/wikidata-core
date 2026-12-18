# Lag en mal uten å skrive Lua

Denne veiledningen viser hvordan du lager infobokser og tabeller fra Wikidata med ferdige oppskrifter – uten å skrive Lua. Du trenger en testwiki der modulpakken er installert (se [prøveplanen](pilot.md)). En [kortversjon](../wiki/Hjelp_Wikidataoppskrift.wikitext) kan kopieres til en hjelpeside på wikien.

> **Merk:** Malnavnene her er prøvenavn. Avklar navn og bruk med malvedlikeholderne før noe publiseres.

## Prøv en ferdig mal

Kopier et av eksemplene til en sandkasse og legg `{{Referanser}}` under, så ser du fotnotene. Manuelle verdier med egne kilder kan stå side om side med verdiene fra Wikidata.

| Du vil vise | Lim inn | Dette skal du se |
|---|---|---|
| En historisk bygning | `{{Infoboks historisk bygning|qid=Q43280}}` | Operahuset i Oslo, tegnet av Snøhetta |
| Et verk | `{{Infoboks bok|qid=Q669694}}` | Henrik Ibsen og utgivelsen i 1879 |
| En verdi i en setning | `Arkitekt var {{Wikidatatekst|qid=Q43280|felt=arkitekt|reserve=ukjent}}.` | Samme arkitekt som i infoboksen |
| Individuell finale | `{{Svømming finale|qid=Q117156561}}` | Pan Zhanle med 46,40 i det lagrede eksemplet |
| Stafett | `{{Svømming stafett|qid=Q117156585}}` | Én rad per lag, med flere navn på hver rad |
| Medaljer for ett land | `{{Medaljeliste|qid=Q140779254}}` | Bare Italias medaljer |
| Alle pallplasser | `{{Medaljeoversikt|qid=Q113553536}}` | Én rad per øvelse |
| Samlet medaljestatistikk | `{{Medaljestatistikk|qid=Q113553536}}` | En stafettseier teller som ett gull |

Uten `qid` bruker malen elementet som er koblet til siden. Wikidata kan ha endret seg siden eksemplene ble hentet, så det du ser, kan avvike litt.

**Slik overstyrer du:**

* **Ett felt i en infoboks:** Skriv en lokal verdi (`|arkitekt=…`), eller `uten` for å skjule feltet. Fjern parameteren for å hente fra Wikidata igjen.
* **Hele infoboksen:** `wikidata=nei` slår av alt automatisk innhold.
* **I løpende tekst:** `verdi=` gir en lokal verdi, og `reserve=` er teksten som vises hvis Wikidata mangler verdien.

## Lag en infoboks

1. Opprett en prøvemal på testwikien, for eksempel «Mal:Infoboks operahus/sandkasse».
2. Lim inn oppskriften nedenfor og lagre.
3. Forhåndsvis `{{Infoboks operahus/sandkasse|qid=Q43280|bilde=uten}}` på en annen side. Bildet skal være borte, og raden «Tegnet av» skal vises.
4. Prøv `|arkitekt=Snøhetta med lokal kilde` for å se en lokal overstyring. Fjern verdien igjen etterpå.

```wikitext
{{#invoke:WikidataOppskrift|infoboks
|grunnlag=bygning
|felt1=bilde
|felt2=arkitekt
|etikett2=Tegnet av
|felt3=byggeår
|felt4=vern
}}
```

**Slik virker oppskriften:**

* `grunnlag` velger et sett med standardfelt (se tabellen under). Uten nummererte felt får du hele settet.
* Med `felt1`, `felt2` … bestemmer du selv hvilke felt som tas med, og i hvilken rekkefølge. Nummeret knytter innstillinger som `etikett2` til riktig felt. Du kan hoppe over numre (1–100).
* `etikett` endrer bare teksten leseren ser. Malparameteren heter fortsatt `arkitekt`.

| Grunnlag | Standardfelt |
|---|---|
| `bygning` | bilde, land, kommune, arkitekt, byggeår, høyde, nettsted |
| `historisk_bygning` | bilde, land, kommune, arkitekt, byggeår, vern, nettsted |
| `bok` | bilde, forfatter, utgitt, språk, sjanger, oversetter, verk |
| `tom` | Ingen – velg minst ett felt i tillegg til eventuelt bilde |

**Sjekk hva Wikidata faktisk beskriver.** `kommune` viser direkte administrativ tilhørighet (P131), og det kan like gjerne være en bydel. `byggeår` bruker etableringstidspunkt (P571); er byggeår og etablering forskjellige, bruker du en lokal verdi. Et verk og en bestemt utgave av det kan ha ulikt språk og utgivelsesår.

### Flere felt og egne egenskaper

Andre ferdige felt er blant annet `befolkning`, `areal`, `født`, `død`, `yrke`, `statsborgerskap` og `grunnlagt` – se hele [feltlisten](../wiki/Modul/WikidataKjerne/egenskaper.lua).

Du kan også bruke en Wikidata-egenskap direkte. Da må du oppgi format:

```wikitext
|felt5=P1619|etikett5=Åpnet|format5=dato|kilde5=krev
```

| Innstilling | Verdier |
|---|---|
| `format` | `lenke` for elementer, `dato` eller `år` for tidspunkt, `mengde` for tall med enhet, `tekst` for ren tekst |
| `kilde` | `vis` viser fotnote når det finnes en godkjent kilde · `skjul` viser aldri fotnote · `krev` utelater verdier uten godkjent kilde |

## Gjenbruk en resultatliste i en annen idrett

Lag «Mal:Min finale/sandkasse» og prøv oppskriften med `qid=Q117156561` og `qid=Q140885764`. Begge konkurransene har deltakere (P710) med tid (P2781) og plassering (P1352).

```wikitext
{{#invoke:WikidataOppskrift|tabell
|grunnlag=individuell_tid
|kolonne1=plassering
|kolonne2=utøver
|kolonne3=tid
|kolonne4=rekord
|kolonne5=kilder
}}
```

* **Nasjon:** Legg til `|kolonne6=nasjon` bare når tilhørighet for konkurransen er registrert (P1268). Statsborgerskap er ingen erstatning.
* **Stafetter:** Velg `grunnlag=stafett` med kolonnene `nasjon` og `utøvere` (flertall). Laget (P1923) har utøverne i P527.
* **Heat og semifinaler:** `innledende_heat` og `semifinaler` viser delkonkurranser med riktig klasse, mens `heat` viser alle deler med deltakere. Bruk kolonnen `resultat`. Kontroller at P1545 virkelig betyr bane før du tar med `bane`.
* **Andre tabelltyper:** `teknisk` passer for hopp og kast, og `verv` og `befolkning` gir helt andre tabeller. Begynn gjerne med bare grunnlaget.
* **Sortering:** `|sorter=plassering` sorterer etter numerisk plassering. `|synkende=ja` snur rekkefølgen og krever `sorter`. Egne kvalifikatorer som kolonner krever P-ID og format.
* **Medaljelister:** krever en kjent medalje (P166). `bruk_plassering=ja` er et tillegg for kontrollerte finaledata – unngå det for innledende runder. Mangler delegasjon, blir landstallene ufullstendige. `klasse=Q…` avgrenser til en konkurranseklasse (P2094).

## Lister fra datasider

Noen lister henter kandidater fra en *dataside* som en bot (ListeriaBot) oppdaterer. Be en vedlikeholder sette opp boten etter [prøveplanen](pilot.md). For en rask test kan du i stedet lage en vanlig sandkasseside med én av radene nedenfor. Bruk hele sidetittelen i `data=`. Eksemplene er korte utdrag.

| Malkall | Innhold på testsiden |
|---|---|
| `{{Bygninger i kommune|qid=Q5245991|data=Bruker:Eksempel/Bygg}}` | `{{Wikidataindeks/rad|gruppe=Q5245991|antall=1|liste=Q43280@P131}}` |
| `{{Bibliografi|qid=Q36661|data=Bruker:Eksempel/Verk}}` | `{{Wikidataindeks/rad|gruppe=Q36661|antall=1|liste=Q669694@P50}}` |
| `{{Utgivelser etter år|qid=Q669694|data=Bruker:Eksempel/Utgaver}}` | `{{Wikidataindeks/rad|gruppe=Q669694|antall=2|liste=Q50249887@P629 Q59994201@P629}}` |

Vil du lage en egen tabell, velger du `grunnlag=bygninger`, `bibliografi` eller `utgivelser`, for eksempel med `kolonne1=tittel|kolonne2=utgivelsesår|kolonne3=språk|kolonne4=kilder`.

* Verk som selv er en utgave av et annet verk (har P629), tas ikke med i bibliografien.
* Utgaver sorteres etter publiseringsdato (P577), med manglende dato sist. Har en utgave flere publiseringsdatoer, bør du kontrollere hvilken som vises.

## Rett en datoside uten å miste andre hendelser

```wikitext
{{Datoside
|dato=1940-04-08
|uke=ja
|erstatning=eksplisitt
|utelat_hendelse=Q475557@P730
|hendelser=
* Lokal omtale av [[MS «Rio de Janeiro»]] med kilde.
}}
```

* Med `erstatning=eksplisitt` fjerner ikke en manuell lenke alene andre automatiske treff om samme element. Du sier selv fra hva som skal bort.
* `utelat_hendelse=Q…@P…` skjuler alle treff på samme sti. Skal bare ett treff bort, bruker du utsagns-ID-en.
* `utelat=Q475557` skjuler hele elementet.
* Uten `erstatning=eksplisitt` gjelder den gamle regelen: en manuell lenke fjerner automatiske treff om samme element.
* `feilsøk=ja` viser hvordan hvert treff er klassifisert.

Skriv manuell tekst i `hendelser`, `fødsler`, `dødsfall`, `tiltredelser`, `priser`, `opprettet`, `verk`, `milepæler` eller `annet`. Ikke rediger radene som boten skriver.

## Før du deler malen

* **Test tre tilfeller:** vanlig visning, tomt felt og lokal overstyring. Husk at `kun_kildebelagt=ja` krever godkjente kilder også på felt der fotnoten er skjult, og at det er skribenten som må vurdere om kilden faktisk dekker opplysningen.
* **Se hva Wikidata gir:** `{{#invoke:WikidataKjerne|forklar|felt=befolkning|qid=Q585}}` lister alle utsagn og forteller hvilke som ble valgt og hvorfor. Lokale overstyringer må du kontrollere i selve artikkelen.
* **Dokumentasjon og TemplateData:** Legg en kopi av oppskriften med `|visning=dok` på dokumentasjonssiden. Forhåndsvis også med `|visning=templatedata`, og kopier hele den viste blokken – med taggene – til dokumentasjonssiden. Oppdater den når feltene endres. Bruk bare ett sett TemplateData per mal.
* **Feilsøking:**

| Melding eller symptom | Kontroller |
|---|---|
| «Ukjent felt», «Ukjent innstilling» o.l. | Stavemåte, nummer og at grunnlaget passer til feltet |
| «Fant ikke datasiden» | Sidetittelen i `data=` |
| «Feil antall» | Sammenlign med siste fullførte botkjøring |
| Tom rad eller manglende verdi | Wikidata, kildekravet og om feltet er skjult lokalt |
