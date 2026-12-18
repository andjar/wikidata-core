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

Du bør få en infoboks om Operahuset i Oslo, med Snøhetta som arkitekt. Prøv å fjerne linjen med `bilde=uten`. Nå kan malen vise bildet fra Wikidata.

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

Hvis malen ikke finner noe navn, blir setningen «Arkitekt var ukjent.» Les alltid gjennom setningen med og uten opplysningen. Prøv også med flere arkitekter. Du kan skrive din egen tekst i `verdi=`.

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
* `{{Medaljestatistikk|qid=Q113553536}}` teller medaljene for hver delegasjon. En stafettseier gir ett gull.

Malene ser etter medaljer i P166. Hvis du har kontrollert at alle resultatene gjelder finaler, kan du også la plasseringene telle med ved å skrive `bruk_plassering=ja`. Bruk `klasse=Q…` for å velge konkurranseklasse (P2094). Medaljer uten kjent delegasjon kan mangle i landets samlede resultat.

Vil du vise hvem som spilte for et lag på en bestemt dato, eller bruke samme liste til både en tabell og en punktliste? [Prøv malene for lagspillere, verv og verk](samlinger.md).

## Lag en bibliografi med en dataside

Her bruker vi det opprinnelige radformatet. Vil du prøve det nye formatet, kan du følge [eksemplet med *Et dukkehjem*](indeksformat.md). Der får du også se hvordan en tabell og en punktliste kan dele en dataside.

Prøv først `{{Infoboks bok|qid=Q669694}}`. Her ser du forfatteren av *Et dukkehjem*. Hvordan går du motsatt vei og finner verkene til Henrik Ibsen?

Til det trenger malen en **dataside**, en side med en liste over verk den skal undersøke. Vanligvis oppdaterer ListeriaBot listen. Du kan prøve med ett verk uten å vente på boten.

1. Lag en sandkasseside, for eksempel «Bruker:Eksempel/Verk». Bytt ut «Eksempel» med brukernavnet ditt.
2. Lagre denne ene linjen på siden.

```wikitext
{{Wikidataindeks/rad|gruppe=Q36661|antall=1|liste=Q669694@P50}}
```

3. Forhåndsvis bibliografien på en annen side. Husk å endre brukernavnet her også.

```wikitext
{{Bibliografi|qid=Q36661|data=Bruker:Eksempel/Verk}}
```

Malen slår opp *Et dukkehjem* (Q669694) og sjekker om Henrik Ibsen (Q36661) står som forfatter (P50). I eksemplet får du ett verk, utgitt i 1879. Enkeltutgaver med P629 hører hjemme i en egen utgaveliste.

### Prøv andre lister

For å vise **utgaver av et verk** kan du lagre denne raden på «Bruker:Eksempel/Utgaver».

```wikitext
{{Wikidataindeks/rad|gruppe=Q669694|antall=2|liste=Q50249887@P629 Q59994201@P629}}
```

Prøv `{{Utgivelser etter år|qid=Q669694|data=Bruker:Eksempel/Utgaver}}`. Utgaver uten utgivelsesdato (P577) kommer sist. Har en utgave flere datoer, bør du sjekke hvilken som vises.

For å vise **bygninger i et område** kan du lagre denne raden på «Bruker:Eksempel/Bygg».

```wikitext
{{Wikidataindeks/rad|gruppe=Q5245991|antall=1|liste=Q43280@P131}}
```

Prøv `{{Bygninger i kommune|qid=Q5245991|data=Bruker:Eksempel/Bygg}}`.

Vil du velge kolonnene selv? Bruk `grunnlag=bibliografi`, `utgivelser` eller `bygninger`. Til en utgaveliste kan du velge `kolonne1=tittel|kolonne2=utgivelsesår|kolonne3=språk|kolonne4=kilder`. Se [prøveplanen](pilot.md) for å få boten til å oppdatere listen.

## Rett én hendelse på en datoside

En *datoside* handler om en bestemt dag. Den henter listen over mulige hendelser fra en *dataside*. Skriv rettelsen på datosiden. Hvis du retter i listen som boten lager, forsvinner endringen neste gang boten oppdaterer den.

Tenk deg at du vil skrive din egen omtale av et skipsforlis 8. april 1940. Du vil beholde andre hendelser som gjelder samme skip.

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

Bytt ut eksempelteksten med din egen omtale og kilde. Med `erstatning=eksplisitt` kan du lenke til artikkelen om skipet uten å skjule andre hendelser. Uten denne innstillingen kan lenken alene fjerne alle automatiske treff om skipet.

* `utelat_hendelse=Q475557@P730` skjuler alle treff på P730 for dette skipet. Bruk ID-en til ett bestemt utsagn hvis bare det ene treffet skal bort.
* `utelat=Q475557` skjuler alle automatiske treff om skipet.
* `feilsøk=ja` viser hvordan malen har fordelt treffene.

Du kan skrive egne punkter i `hendelser`, `fødsler`, `dødsfall`, `tiltredelser`, `priser`, `opprettet`, `verk`, `milepæler` og `annet`.

## Før du deler malen

Prøv malen med en opplysning som finnes på Wikidata, en som mangler, og en du har skrevet inn selv. Sjekk også at fotnotene står ved riktig opplysning. Wikidata kan ha endret seg siden eksemplene ble laget.

**Lag en hjelpeside for malen.** Kopier oppskriften til malens dokumentasjonsside og legg til `|visning=dok` i kopien. Da får du en oversikt over feltene. Forhåndsvis deretter en kopi med `|visning=templatedata`. Kopier hele teksten fra og med `<templatedata>` til og med `</templatedata>` til dokumentasjonssiden. Det er denne teksten det visuelle redigeringsverktøyet bruker. Ha bare én slik blokk per mal, og oppdater den når feltene endres.

### Hvis noe mangler

| Hva ser du? | Hva kan du gjøre? |
| --- | --- |
| «Ukjent felt» eller «Ukjent innstilling» | Sjekk stavemåten og om nummeret er det samme for feltet og etiketten. |
| «Fant ikke datasiden» | Sjekk at hele sidetittelen står i `data=`, også «Bruker:» eller «Mal:». |
| «Feil antall» | Tell ulike Q-ID-er i raden. Sjekk når boten sist oppdaterte listen. |
| En opplysning mangler | Se etter `uten` i malen. Sjekk deretter hva som står på Wikidata, og om malen krever kilde. |

Lurer du på hvorfor akkurat dette folketallet ble valgt for Oslo? Prøv `{{#invoke:WikidataKjerne|forklar|felt=befolkning|qid=Q585}}` i sandkassen. Du får se hvilke utsagn malen valgte fra Wikidata. Verdier som er skrevet inn i artikkelen, må du sjekke der.
