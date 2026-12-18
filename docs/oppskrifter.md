# Lag en mal uten å skrive Lua

Bruk en testwiki med modulpakken installert. [Kortversjonen](../wiki/Hjelp_Wikidataoppskrift.wikitext) kan kopieres til en hjelpeside. Malene her er prøvenavn. Avklar navn og bruk med malvedlikeholderne før publisering.

## Prøv en ferdig mal

Kopier ett av eksemplene til sandkassen. Sett `{{Referanser}}` nedenfor. Du kan beholde manuelle verdier med egne kilder.

| Du vil vise | Lim inn | Se etter |
|---|---|---|
| En historisk bygning | `{{Infoboks historisk bygning|qid=Q43280}}` | Operahuset i Oslo og Snøhetta |
| Et verk | `{{Infoboks bok|qid=Q669694}}` | Henrik Ibsen og utgivelsen i 1879 |
| En verdi i en setning | `Arkitekt var {{Wikidatatekst|qid=Q43280|felt=arkitekt|reserve=ukjent}}.` | Samme arkitekt som i boksen |
| Individuell finale | `{{Svømming finale|qid=Q117156561}}` | Pan Zhanle med 46,40 i det lagrede eksemplet |
| Lag | `{{Svømming stafett|qid=Q117156585}}` | Én rad per lag og flere navn på raden |
| Medaljer for Italia | `{{Medaljeliste|qid=Q140779254}}` | Bare Italias medaljer |
| Alle pallplasser | `{{Medaljeoversikt|qid=Q113553536}}` | Én rad per øvelse |
| Samlet resultat | `{{Medaljestatistikk|qid=Q113553536}}` | Én stafettseier gir ett gull |

Når du fjerner `qid`, brukes elementet knyttet til siden. Wikidata kan være endret siden eksemplene ble hentet. Bruk en lokal verdi eller `uten` for et infoboksfelt. Fjern overstyringen for å hente på nytt. `wikidata=nei` slår av automatisk feltinnhold i infoboksen. I løpende tekst bruker du `verdi=` for en lokal verdi og `reserve=` hvis feltet mangler.

## Lag en infoboks

1. Opprett en prøvemal med et nytt navn på testwikien, for eksempel «Mal:Infoboks operahus/sandkasse».
2. Lim inn oppskriften nedenfor og lagre prøvemalen.
3. Forhåndsvis `{{Infoboks operahus/sandkasse|qid=Q43280|bilde=uten}}` på en annen side. Sjekk at bildet er borte og at «Tegnet av» vises.
4. Prøv `|arkitekt=Snøhetta med lokal kilde`. Fjern verdien etter testen.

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

Uten nummererte felt får du hele grunnlaget. Med nummererte felt velger du hele listen og rekkefølgen. Nummeret knytter en innstilling til riktig felt. Du kan hoppe over et nummer. Etiketten endrer teksten leseren ser. Malparameteren heter fortsatt `arkitekt`.

| Grunnlag | Standardfelt |
|---|---|
| `bygning` | bilde, land, kommune, arkitekt, byggeår, høyde, nettsted |
| `historisk_bygning` | bilde, land, kommune, arkitekt, byggeår, vern, nettsted |
| `bok` | bilde, forfatter, utgitt, språk, sjanger, oversetter, verk |
| `tom` | Velg minst ett felt i tillegg til eventuelt bilde |

Kontroller hva Wikidata faktisk beskriver. `kommune` viser direkte administrativ tilhørighet (P131), som også kan være en bydel. `byggeår` bruker etableringstidspunkt (P571). Bruk en lokal verdi dersom byggeår og etablering er ulike. Et verk og en bestemt utgave kan ha ulikt språk og utgivelsesår.

Andre felt er blant annet `befolkning`, `areal`, `født`, `død`, `yrke`, `statsborgerskap` og `grunnlagt`. Se [feltlisten](../wiki/Modul/WikidataKjerne/egenskaper.lua). Du kan også bruke en Wikidata-egenskap direkte, for eksempel `|felt5=P1619|etikett5=Åpnet|format5=dato|kilde5=krev`. Bruk `lenke` for elementer, `dato` eller `år` for tid, `mengde` for tall med enhet og `tekst` for ren tekst. `kilde5=vis` viser tilgjengelige fotnoter. `skjul` skjuler fotnoten. `krev` utelater verdier uten godkjent kilde.

## Gjenbruk en resultatliste i en annen idrett

Lag «Mal:Min finale/sandkasse» og prøv oppskriften med `qid=Q117156561` og `qid=Q140885764`. Begge har deltakere (P710) med tid (P2781) og plassering (P1352).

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

* Legg til `|kolonne6=nasjon` bare når tilhørighet er registrert for konkurransen (P1268). Statsborgerskap er ingen erstatning.
* For stafetter velger du `grunnlag=stafett`, `nasjon` og `utøvere` i flertall. Laget (P1923) har utøvere i P527.
* Velg `innledende_heat` eller `semifinaler` for deler med riktig klasse. `heat` viser alle deler med deltakere. Bruk `resultat` som kolonne. Kontroller at P1545 faktisk betyr bane før du tar med `bane`.
* Prøv `teknisk` for hopp eller kast. `verv` og `befolkning` gir andre tabelltyper. Start gjerne med bare grunnlaget.
* Bruk `|sorter=plassering` for numeriske plasseringer. Du kan bruke `|synkende=ja` sammen med `sorter`. Egne kvalifikatorer krever P-ID og format.
* Medaljelistene krever en kjent medalje (P166). `bruk_plassering=ja` er en ekstra mulighet for kontrollerte finaledata. Unngå innledende runder. Manglende delegasjon gir ufullstendige landstall. `klasse=Q…` avgrenser til konkurranseklasse P2094.

## Tre lister med datasider

Be en vedlikeholder sette opp boten etter [prøveplanen](pilot.md). For en rask test kan du lage en vanlig sandkasseside med bare én av radene nedenfor. Bruk hele sidetittelen i `data=`. Eksemplene er korte utvalg.

| Malkall | Innhold på den tilhørende testsiden |
|---|---|
| `{{Bygninger i kommune|qid=Q5245991|data=Bruker:Eksempel/Bygg}}` | `{{Wikidataindeks/rad|gruppe=Q5245991|antall=1|liste=Q43280@P131}}` |
| `{{Bibliografi|qid=Q36661|data=Bruker:Eksempel/Verk}}` | `{{Wikidataindeks/rad|gruppe=Q36661|antall=1|liste=Q669694@P50}}` |
| `{{Utgivelser etter år|qid=Q669694|data=Bruker:Eksempel/Utgaver}}` | `{{Wikidataindeks/rad|gruppe=Q669694|antall=2|liste=Q50249887@P629 Q59994201@P629}}` |

For en egen tabell kan du velge `grunnlag=bygninger`, `bibliografi` eller `utgivelser`. Bruk for eksempel `kolonne1=tittel|kolonne2=utgivelsesår|kolonne3=språk|kolonne4=kilder`. Verk med P629 utelates fra bibliografien. Utgaver sorteres på P577, med manglende dato sist. Ved flere publiseringsdatoer må du kontrollere hvilken som vises.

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

Med eksplisitt erstatning vil lenken alene ikke fjerne andre treff. En nøkkel skjuler alle treff på samme sti. Bruk en konkret utsagns-ID hvis bare ett treff skal bort. `utelat=Q475557` skjuler hele elementet. Standardmodusen beholder gammel lenkebasert utelatelse. `feilsøk=ja` viser klassifiseringen. Legg manuell tekst i `hendelser`, `fødsler`, `dødsfall`, `tiltredelser`, `priser`, `opprettet`, `verk`, `milepæler` eller `annet`. Ikke rediger botens rader.

## Før du deler malen

* Sjekk normalvisning, tomt felt og lokal overstyring. `kun_kildebelagt=ja` krever godkjente kilder også når fotnoter skjules. Forfatteren må selv vurdere hva kilden dekker.
* Bruk `{{#invoke:WikidataKjerne|forklar|felt=befolkning|qid=Q585}}` for å se utvalget fra Wikidata. Lokale overstyringer må du kontrollere i artikkelen.
* Lag en kopi av oppskriften på dokumentasjonssiden med `|visning=dok`. Forhåndsvis også `|visning=templatedata`. Kopier hele den viste blokken med taggene til dokumentasjonssiden. Oppdater den etter feltendringer. Bruk ett sett TemplateData per mal.
* Ved feil, kontroller stavemåte, nummer og at malens grunnlag passer. Ved «fant ikke datasiden», kontroller sidetittelen. Ved «feil antall», sammenlign med siste fullførte botkjøring. Ved tom rad, sjekk Wikidata, kildekrav og lokal skjuling.
