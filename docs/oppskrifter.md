# Lag en mal med opplysninger fra Wikidata

Vil du vise hvem som tegnet en bygning? Her lager vi først en infoboks som viser navnet på arkitekten. Så bruker vi den samme opplysningen i en setning. Du trenger bare å kunne redigere wikitekst.

Eksemplene forutsetter at noen har [installert prøvemalene](pilot.md) på wikien. Bruk en sandkasse. Malene kan ha andre navn på Wikipedia.

## Prøv en infoboks i sandkassen

Lim inn dette og velg «Forhåndsvisning».

```wikitext
{{Infoboks historisk bygning
|qid=Q43280
|bilde=uten
}}
{{Referanser}}
```

Du bør få en infoboks om Operahuset i Oslo, med Snøhetta som arkitekt. Prøv å fjerne linjen med `bilde=uten`. Nå kan malen vise bildet fra Wikidata. Bildet får navnet på elementet som alt-tekst for lesere som ikke ser det. Skriv `|alt=` for å gi en bedre beskrivelse selv.

`Q43280` er nummeret til [Operahuset på Wikidata](https://www.wikidata.org/wiki/Q43280). I en artikkel som allerede er knyttet til riktig element, kan du sløyfe hele linjen med `qid`. I sandkassen trenger du den for å fortelle malen hvilken bygning du vil se.

### Skriv inn en opplysning selv

Legg til `|arkitekt=[[Snøhetta (arkitektfirma)|Snøhetta]]` i malen. Da bruker infoboksen teksten din. Legg ved en kilde som dekker det du skriver. Hvis du fjerner linjen, henter malen navnet fra Wikidata igjen.

* Skriv `|arkitekt=uten` for å skjule hele raden.
* Skriv `|wikidata=nei` for å fylle ut infoboksen selv.
* Skriv `|kun_kildebelagt=ja` for å utelate opplysninger fra Wikidata som mangler en brukbar kilde. Åpne kilden og sjekk at den faktisk sier det som står i infoboksen.
* Skriv `|referanser=nei` for å skjule fotnotene fra Wikidata. Et eventuelt krav om kilde gjelder fortsatt.

### Bruk arkitektens navn i en setning

```wikitext
Arkitekt var {{Wikidatatekst|qid=Q43280|felt=arkitekt|reserve=ukjent}}.
```

Hvis malen ikke finner noe navn, blir setningen «Arkitekt var ukjent.» Har bygningen flere arkitekter, skriver malen dem som en vanlig norsk oppramsing: «A, B og C». Les alltid gjennom setningen både med én, flere og ingen verdier, slik at verbet og resten av setningen passer. Du kan skrive din egen tekst i `verdi=`.

`{{Wikidatatekst}}` håndterer også `ordfører`, `fylke`, `adm_senter`, `høyeste_punkt`, `leder`, `rødliste` og `befolkning` (samme kjerne brukes av `{{Befolkning}}` og `{{Wikidata-kilde}}`), med valgfrie parametre som `format=` (`tall_og_år`, `tall`, `år`, `dato`, `kilde`), `stor_forbokstav=ja` og `maks_alder=`.

## Lag en ny infoboks

Tenk deg at du vil lage en mal for operahus. Du vil ha en rad med overskriften «Tegnet av», og du vil selv velge hvilke andre opplysninger som skal være med.

**På malsiden** oppretter du «Mal:Infoboks operahus/sandkasse». Lim inn oppskriften og lagre siden.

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

**På en annen side** forhåndsviser du den nye malen.

```wikitext
{{Infoboks operahus/sandkasse|qid=Q43280|bilde=uten}}
```

Nå skal det stå «Tegnet av» ved navnet på arkitekten. Parameteren i artikkelen heter fortsatt `arkitekt`. Tallet 2 i `etikett2` forteller at teksten hører til `felt2`. Flytter du feltet, må du gi etiketten samme nummer.

### Velg hvilke felt som skal være med

Hvis du bare oppgir `grunnlag`, får du alle feltene i den tilsvarende raden nedenfor. Så snart du skriver `felt1` eller et annet nummerert felt, **erstatter listen din hele standardlisten**. Bruk tall fra 1 til 100. Du kan hoppe over numre.

| Grunnlag | Felt som følger med |
| --- | --- |
| `bygning` | bilde, land, kommune, arkitekt, byggeår, høyde, nettsted |
| `historisk_bygning` | bilde, land, kommune, arkitekt, byggeår, vern, nettsted |
| `bok` | bilde, forfatter, utgitt, språk, sjanger, oversetter, verk |
| `tom` | Velg selv minst ett felt i tillegg til et eventuelt bilde. |

Sjekk hva opplysningene gjelder. Feltet `kommune` viser det administrative området bygningen tilhører (P131). Det kan være en bydel. Feltet `byggeår` bruker datoen da noe ble opprettet (P571). Et teater kan ha blitt grunnlagt lenge før dagens teaterbygning ble reist.

Du kan også bruke `befolkning`, `areal`, `født`, `død`, `yrke`, `statsborgerskap` og `grunnlagt`. Se [alle feltnavnene](../wiki/Modul/WikidataKjerne/egenskaper.lua).

### Legg til kart

Skriv `|felt5=kart` (eller et annet ledig nummer) for å vise koordinatene og et kart nederst i boksen. Koordinatene hentes fra Wikidata (P625). Kartet lages med Kartographer, så wikien må ha den utvidelsen. I artikkelen kan bidragsyteren

* skrive egne koordinater i `koordinater`, for eksempel `59.9075, 10.7531` eller `59°54′27″N 10°45′11″Ø`, eller bruke `lat` og `long`
* velge utsnitt med `zoom`, fra 0 (hele jorden) til 18
* bruke en egen kartfil med `kart=Fil:…` og `karttekst`
* skjule kartet med `kart=nei`, eller koordinatene og kartet med `koordinater=uten`

Koordinater på andre himmellegemer enn jorden gir ikke kart. Med `kun_kildebelagt=ja` må koordinatene på Wikidata ha en brukbar kilde.

### Legg til åpningsdato

På Wikidata har hver egenskap et P-nummer. [P1619](https://www.wikidata.org/wiki/Property:P1619) er datoen for den offisielle åpningen. Legg disse linjene rett før de to siste klammeparentesene i oppskriften.

```wikitext
|felt5=P1619
|etikett5=Åpnet
|format5=dato
|kilde5=krev
```

Med et P-nummer må du også velge format. Bruk `lenke` for et Wikidata-element, `dato` eller `år` for et tidspunkt, `mengde` for tall med enhet og `tekst` for vanlig tekst.

Her vil raden «Åpnet» bare vises hvis åpningsdatoen har en kilde som malen kan bruke. Med `kilde5=vis` vises datoen også uten kilde, og med `kilde5=skjul` skjules fotnoten.

## Lag en resultatliste som passer til flere idretter

Opprett «Mal:Min finale/sandkasse» med denne oppskriften.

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

Prøv begge løpene på en annen side.

```wikitext
{{Min finale/sandkasse|qid=Q117156561}}
{{Min finale/sandkasse|qid=Q140885764}}
{{Referanser}}
```

I det lagrede eksemplet fra svømmefinalen står Pan Zhanle med tiden 46,40. Oppskriften virker også for friidrettsløpet fordi resultatene er registrert på samme måte. Finn en deltaker (P710) på Wikidata. Under navnet står tiden (P2781) og plasseringen (P1352). Slike tilleggsopplysninger kalles *kvalifikatorer*.

**Før du bruker malen i en ny konkurranse**, sjekk hvor resultatene står. Her er noen vanlige varianter.

| Hva vil du vise? | Hva må du sjekke? |
| --- | --- |
| Land | Legg til `kolonne6=nasjon` når det står hvem utøveren representerte i konkurransen (P1268). Statsborgerskapet kan være et annet. |
| Stafett | Velg `grunnlag=stafett`. Bruk `nasjon` og `utøvere` i flertall. Deltakerne på laget (P1923) må stå under P527. |
| Heat eller semifinaler | Velg `innledende_heat` eller `semifinaler` og bruk kolonnen `resultat`. Valget `heat` tar med alle deler som har deltakere, også en eventuell finale. |
| Bane | Bruk `bane` bare når rekkefølgen i P1545 faktisk angir banenummeret. |
| Hopp eller kast | Prøv `grunnlag=teknisk` uten å angi kolonner. Sjekk at hvert forsøk har fått sin egen kolonne. |

For å sortere etter plassering skriver du `|sorter=plassering`. Legg til `|synkende=ja` for å snu rekkefølgen. Du kan bruke andre kvalifikatorer som kolonner ved å oppgi P-nummer og format.

Prøv gjerne `{{Svømming stafett|qid=Q117156585}}` for å se en ferdig tabell med én rad per lag. For helt andre emner kan du starte med `{{#invoke:WikidataOppskrift|tabell|grunnlag=verv}}` eller bytte ut `verv` med `befolkning`.

### Vis medaljer

* `{{Medaljeliste|qid=Q140779254}}` viser Italias medaljer. Her bruker du nummeret til delegasjonen.
* `{{Medaljeoversikt|qid=Q113553536}}` viser hvem som tok medalje i hver øvelse. Her bruker du nummeret til mesterskapet.
* `{{Wikidata-medaljestatistikk|qid=Q113553536}}` teller medaljene for hver delegasjon. En stafettseier gir ett gull.

Malene ser etter medaljer i P166. Hvis du har kontrollert at alle resultatene gjelder finaler, kan du også la plasseringene telle med ved å skrive `bruk_plassering=ja`. Bruk `klasse=Q…` for å velge konkurranseklasse (P2094). Medaljer uten kjent delegasjon kan mangle i landets samlede resultat.

Vil du vise hvem som spilte for et lag på en bestemt dato, eller bruke samme liste til både en tabell og en punktliste? [Prøv malene for lagspillere, verv og verk](samlinger.md).

## Lag en bibliografi med en dataside

Prøv `{{Infoboks bok|qid=Q669694}}`. Her ser du hvem som skrev *Et dukkehjem*. Vil du gå motsatt vei og vise verkene til Henrik Ibsen? Begynn med ett verk du kjenner.

```wikitext
{{Bibliografi|qid=Q36661|elementer=Q669694}}
{{Referanser}}
```

Malen sjekker om Henrik Ibsen (Q36661) står som forfatter (P50) av verket. Du skal få én rad med *Et dukkehjem* fra 1879.

Når listen vokser, kan du la ListeriaBot finne verkene. [Lag en dataside med samme verk](indeksformat.md) og bytt ut `elementer=Q669694` med `data=Bruker:Eksempel/Verk`. Bytt deretter ut `Bibliografi` med `Verk i punktliste`. Du får samme verk i en punktliste.

### Prøv andre lister

Enkeltutgaver hører hjemme i en egen liste. Her er to utgaver av *Et dukkehjem* og et eksempel med én bygning i Oslo.

```wikitext
{{Utgivelser etter år|qid=Q669694|elementer=Q50249887 Q59994201}}
{{Bygninger i kommune|qid=Q5245991|elementer=Q43280}}
```

Vil du velge kolonnene selv? Bruk `grunnlag=bibliografi`, `utgivelser` eller `bygninger`. Til en utgaveliste kan du velge `kolonne1=tittel|kolonne2=utgivelsesår|kolonne3=språk|kolonne4=kilder`. Se [prøveplanen](pilot.md) for å få boten til å oppdatere listen.

## Rett én hendelse på en datoside

En *datoside* handler om en bestemt dag. Den henter listen over mulige hendelser fra en *dataside*. Skriv rettelsen på datosiden. Hvis du retter i listen som boten lager, forsvinner endringen neste gang boten oppdaterer den.

Tenk deg at du vil skrive din egen omtale av et skipsforlis 8. april 1940. Du vil beholde andre hendelser som gjelder samme skip.

```wikitext
{{Datoside
|dato=1940-04-08
|uke=ja
|utelat_hendelse=Q475557@P730
|hendelser=
* Lokal omtale av [[MS «Rio de Janeiro»]] med kilde.
}}
```

Bytt ut eksempelteksten med din egen omtale og kilde. En lenke til skipet skjuler ingen hendelser. Sjekk at omtalen bare står én gang etter at du har lagt inn unntaket.

* `uke=nei` skjuler ISO-ukenummeret (vises automatisk for gregorianske datoer fra og med 1973; bruk `uke=ja` på tidligere gregorianske datoer).
* `merkedager=nei` skjuler norske helligdager og primstav-merkedager. Datoer før 1. mars 1700 vises etter den julianske kalenderen.
* `utelat_hendelse=Q475557@P730` skjuler alle treff på P730 for dette skipet. Bruk ID-en til ett bestemt utsagn hvis bare det ene treffet skal bort.
* `utelat=Q475557` skjuler alle automatiske treff om skipet.
* `feilsøk=ja` viser hvordan malen har fordelt treffene.

**Når noen overtar et verv.** Malen kan skrive «X tok over for Y som Z» når Wikidata oppgir hvem som var forgjenger eller etterfølger. To personer som tiltrer og fratrer samme dag, kan ha hatt hvert sitt verv med samme tittel. Derfor er dato og tittel alene ikke nok. Sjekk begge kildene når malen slår sammen to hendelser.

Du kan skrive egne punkter i `hendelser`, `fødsler`, `dødsfall`, `tiltredelser`, `priser`, `opprettet`, `verk`, `milepæler` og `annet`.

## Merknader i tabeller, etterfølgerboks og eksterne lenker

* **Merknader i tabeller:** Legg inn redaksjonelle kommentarer med `|merknader=` (én per linje: `utsagn-ID: tekst`, `QID (ÅÅÅÅ): tekst`, `QID: tekst` eller `1941–1945: tekst`). Kolonnen «Merknad» vises automatisk bare når den har innhold.
* **Etterfølgerboks:** `{{Etterfølgerboks}}` henter `P39`-verv med forgjenger (`P1365`) og etterfølger (`P1366`), slår sammen sammenhengende perioder og støtter `embete=`, `klasse=`, `alle=ja`, `kun_kildebelagt=ja`, `utelat=` og `merknader=`.
* **Eksterne lenker:** `{{Wikidatalenker}}` viser grupperte lenker til norske oppslagsverk, registre, kultur- og idrettsdatabaser (`grupper=oppslagsverk, registre, kultur, idrett`, `kun=`, `utelat=`, `nettsted=nei`, `overskrift=ja`).

## Før du deler malen

Prøv malen med en opplysning som finnes på Wikidata, en som mangler, og en du har skrevet inn selv. Sjekk også at fotnotene står ved riktig opplysning. Wikidata kan ha endret seg siden eksemplene ble laget.

**Lag en hjelpeside for malen.** Kopier oppskriften til malens dokumentasjonsside og legg til `|visning=dok` i kopien. Da får du en oversikt over feltene. Forhåndsvis deretter en kopi med `|visning=templatedata`. Kopier hele teksten fra og med `<templatedata>` til og med `</templatedata>` til dokumentasjonssiden. Det er denne teksten det visuelle redigeringsverktøyet bruker. Ha bare én slik blokk per mal, og oppdater den når feltene endres.

### Hvis noe mangler

| Hva ser du? | Hva kan du gjøre? |
| --- | --- |
| «Ukjent felt» eller «Ukjent innstilling» | Sjekk stavemåten og om nummeret er det samme for feltet og etiketten. |
| «Fant ikke datasiden» | Sjekk at hele sidetittelen står i `data=`, også «Bruker:» eller «Mal:». |
| «Feil antall nøkler» | Listen kan ha blitt avkortet. Sjekk siste oppdatering med den som driver boten. ListeriaBot fyller ut `antall` automatisk. |
| En opplysning mangler | Se etter `uten` i malen. Sjekk deretter hva som står på Wikidata, og om malen krever kilde. |

Lurer du på hvorfor akkurat dette folketallet ble valgt for Oslo? Prøv `{{#invoke:WikidataKjerne|forklar|felt=befolkning|qid=Q585}}` i sandkassen. Du får se hvilke utsagn malen valgte fra Wikidata. Verdier som er skrevet inn i artikkelen, må du sjekke der.
