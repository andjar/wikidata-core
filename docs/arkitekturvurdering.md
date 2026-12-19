# Arkitekturvurdering av WikidataKjerne

> Historisk vurdering fra før pilotendringene. Se [endringsloggen](../CHANGELOG.md) og [prøveplanen](pilot.md) for dagens status.

**Konklusjon.** Behold de tre visningsformene og samle reglene for hvilke utsagn de kan bruke. Dagens kode deler allerede det meste av Wikidata-tilgangen. Det som kan gi leserne forskjellige svar, er at flere moduler avgjør på egen hånd hva som teller som en total, en konflikt eller en gyldig kilde.

Vurderingen gjelder `main` ved `1eca6a5` og endringsgrenen ved `8eb32f1`. Kodehenvisningene gjelder sistnevnte. Eksemplene er undersøkt i det lokale Scribunto-miljøet. De beskriver mulige utfall på konstruerte data og lagrede uttrekk. De er ikke observasjoner av feil i publiserte artikler.

[Gå til vurderingen av Datoside](#datoside-som-prøve-på-arkitekturen)

## Hva bør vi beholde?

* [snak.lua](../wiki/Modul/WikidataKjerne/snak.lua) leser verdier og kvalifikatorer uten oppslag. Det gjør den godt egnet som grunnlag for sammenligning og testing.
* [definisjon.lua](../wiki/Modul/WikidataKjerne/definisjon.lua) deler argumentlesing, arv og validering mellom motorene. Et feltnavn eller en kolonne skal fremdeles kunne endres uten å endre motoren.
* [Tabell/motor.lua](../wiki/Modul/Tabell/motor.lua#L372-L411) skiller allerede mellom å finne elementer, hente utsagn og etterbehandle rader. Behold grensesnittet for radkilder og domenespesifikke formaterere.
* [Infoboksen](../wiki/Modul/Infoboks/felles/sted.lua#L36-L45) og [brødteksten](../wiki/Modul/Befolkning.lua#L47-L55) bruker begge `hentBefolkning`. Dette er et godt mønster for egenskaper der redaksjonen ønsker samme svar på tvers av visninger.
* Behold testene mot lagrede data og eldre moduler. De viser hvilke forskjeller som er bevisste. Utvid dem med små prøver der bare én forutsetning endres om gangen.

## Funn som påvirker innholdet

### 1. Et delområde kan bli presentert som hele kommunen

Legg inn ett kildebelagt P1082-utsagn med verdi 321, tidspunkt i 2024 og P518 som peker på et delområde. Både infoboks og brødtekst viser 321 (2024). [Befolkningstabellen](../wiki/Modul/Tabell/befolkning.lua#L7) viser ingen folketall. [hentSisteMedDato](../wiki/Modul/WikidataKjerne.lua#L389-L407) utelukker delområder først når det finnes minst én total.

**Anbefaling.** Definer «folketall for hele området» én gang. La en manglende total gi tomt felt eller lokal reservetekst. Vis en delmengde bare når området er angitt. Tabellen kan fortsatt vise historikk og brødteksten bare siste kildebelagte verdi. Avklar særskilt hvordan ukjent P518 skal behandles.

**Test før endring.** Prøv bare delområde, total og nyere delområde, samt ukildebelagt total og kildebelagt delområde. Sammenlign valgt utsagn og tidspunkt i tillegg til synlig tekst.

### 2. Et sitat kan få navnet til feil person

Gi to personer ulike eksterne ID-er (P4342), uten eksplisitt kildetittel, og kall `lagRefTagger` med samme kontekst. I prøven fikk både Annas og Bjørns lenke tittelen «Anna». [Tabellmotoren](../wiki/Modul/Tabell/motor.lua#L284-L287) sender riktig element for raden. [kilde.lua](../wiki/Modul/WikidataKjerne/kilde.lua#L770-L783) beholder den første etiketten i konteksten og [bruker den som reservetittel](../wiki/Modul/WikidataKjerne/kilde.lua#L697-L700). Dette gjelder tabeller som lager slike fotnoter for flere elementer. Dagens ordførerdefinisjon har en felles kildetekst.

**Anbefaling.** Del registeret over fotnoter i én visning. Finn reservetittelen ut fra det aktuelle elementet, med den eksisterende etikettbufferen. Test begge radrekkefølger, samme kilde brukt to ganger og eksplisitt tittel. Sjekk både synlig sitat og COinS.

### 3. Kildekrav og visning av fotnoter er blandet sammen

Med `kun_kildebelagt=ja` ble en ukildebelagt hjemmeside (P856) og et ukildebelagt bilde (P18) fortsatt vist i prøvene. [Motoren](../wiki/Modul/Infoboks/motor.lua#L716-L720) unntar felt med `kilde='skjul'` fra det globale kravet. [Bildeoppslaget](../wiki/Modul/Infoboks/motor.lua#L453-L460) går direkte til første beste utsagn. [Forslaget til Torget](torget_forslag.md#L71) lover kildekrav på alle felt.

**Redaksjonelt valg.** Avklar hvilke felt som eventuelt skal være unntatt. Skill mellom «må ha kilde» og «skal vise fotnote». La den globale innstillingen gjelde alle Wikidata-felt med mindre et unntak er uttrykkelig vedtatt og dokumentert. Lokale verdier behandles separat.

Et tilsvarende skille trengs i [hentSisteMedDato](../wiki/Modul/WikidataKjerne.lua#L456-L464). Med ett kildebelagt utsagn, `krevKilde=false` og `medRef=false` ble status `ukildebelagt` fordi kildevurderingen var hoppet over. Bruk en egen status for «ikke vurdert» eller gjør vurderingen når status etterspørres. Unngå å laste alle kildene bare for å beregne status.

### 4. Listeria-leseren kan gi en tom tabell uten varsel

[Ordførerlisten](../wiki/Modul/Tabell/ordforere.lua) bruker datasiden til å finne personer og verv. P39 og kvalifikatorene hentes fra Wikidata. Det gir et nyttig skille mellom hvem som kan være med og hvilke opplysninger som kan vises.

[Leseren](../wiki/Modul/Tabell/format/embete.lua#L124-L149) tar første malkall med riktig `kid` uansett malnavn. Sett `{{Annen|kid=Q499575}}` foran gyldige rader i [Haram-prøven](../tests/test_tabell_ordforere.py). Resultatet går fra 16 HTML-rader til null, uten varsel. En utkommentert rad ga samme utslag.

**Anbefaling.** Flytt lesing av det avgrensede radformatet ut av embetsmodulen. Godta bare avtalt radmal, hopp over kommentarer, kontroller påkrevde felt og hele Q-ID-er og meld fra om duplikater. Skill manglende side, ugyldig rad, manglende kommune og gyldig tomt resultat. Behold kommunens feltkobling, sammenslåing av perioder og beregning av sluttår i domenemodulen.

Lagre spørring, forventede kolonner, eksempel på generert side og oppdateringsrutine sammen. Registrer genereringstid hvis produsenten kan levere den. En ny P39 kan være riktig på Wikidata lenge før en ny person finnes på datasiden. Test også bortfall av en P39 mens personen fremdeles står i listen. Selve botkjøringen er ikke verifisert her.

## Slik kan kjernen forenkles

[utvalg.lua](../wiki/Modul/WikidataKjerne/utvalg.lua#L118-L250) og [hentSisteMedDato](../wiki/Modul/WikidataKjerne.lua#L427-L486) har hver sin logikk for rang, dato, kildevurdering og sammenligning. På endringsgrenen regnes 2 meter og 2 centimeter som to ulike verdier i `utvalg`, mens `hentSisteMedDato` melder at det ikke er konflikt. På `main` overser begge enheten. Dette er et konkret eksempel på at én rettelse ikke når alle brukerne.

1. Lag én sammenligningsfunksjon for råverdier. Test enhet, språk, datoens presisjon og kalender. Hold sammenligning atskilt fra lokalisert tekst og avrunding.
2. Trekk ut felles rangering og kildevurdering. La egenskapsreglene avgjøre hvilke kandidater som er relevante. Behold den trinnvise vurderingen av kilder slik at eldre kandidater kan hoppes over.
3. Returner valgt originalutsagn, element, egenskap, tidspunkt, kildestatus og konfliktinformasjon. La visningen lage tekst, lenker, kategorier og fotnoter. Behold dagens offentlige funksjoner som omslag mens kallene flyttes.
4. Samle de smale Wikibase-oppslagene i en modul uten avhengighet til kilde- eller visningskode. Da kan [navn.lua](../wiki/Modul/WikidataKjerne/navn.lua#L60-L62) bruke samme tilgang uten å få kjernen som argument eller gå direkte til Wikibase. Behold `snak.lua` fri for oppslag.

Begynn med P1082. Vent med å generalisere til flere egenskaper til samme mekanisme er prøvd på en annen type opplysning, for eksempel verv med P580/P582. En tabell med historikk og en infoboks med én nåverdi trenger forskjellige utvalg, men kan dele regelen for hvilke utsagn som gjelder samme sak.

## Gjenbruk på andre språkversjoner

Behold norske malparametre og veiledninger. Dokumenter det lille grensesnittet mellom delene også på engelsk, med ett eksempel på en radkilde, et valgt utsagn og en formaterer. En språkversjon skal kunne bytte lokal praksis uten å kopiere utvalgsalgoritmen.

| Ansvar | Eksempler fra dagens kode | Anbefalt plassering |
|---|---|---|
| Felles databehandling | Snaks, rang, datointervall, kvalifikatorer og kildeidentitet | Felles Lua-moduler uten oversatte visningsstrenger |
| Språk og skrivemåte | [Etikettvalg](../wiki/Modul/WikidataKjerne.lua#L19), [historiske navn](../wiki/Modul/WikidataKjerne/navn.lua#L9), [språknavn i kilder](../wiki/Modul/WikidataKjerne/kilde.lua#L525), datorekkefølge og tall | Innholdsspråk fra MediaWiki, meldinger, lokale formaterere og ordnet liste over reservespråk |
| Lokal redaksjonell praksis | Prioriterte kilder, grensen på 115 år, kategorier, kildekrav | Egen konfigurasjon per wiki, uavhengig av språk |
| Lokale maler og fagregler | [Rødliste og norske SVG-filer](../wiki/Modul/WikidataKjerne/formater.lua#L303-L319), flagg, embetsperioder | Domenemoduler etter mønster fra tabellene |

Bruk MediaWikis navneromsinformasjon til filer og kategorier. Gjør også modultitler og datafilstier flyttbare ved installasjon. [Testmiljøet](../harness/scribunto.py#L763-L765) må kunne velge innholdsspråk, nettsted, etikettprioritet og tallformat. Prøv norsk og en annen språkversjon på de samme utsagnene. Med lik redaksjonell praksis skal valgt utsagn være likt, mens lenkemål, datoer og kildetekst kan variere. Test deretter to forskjellige redaksjonelle regler på samme språk.

**Vedlikehold av kildeinformasjon.** [kildescore.json](../wiki/Modul/WikidataKjerne/data/kildescore.json) inneholder også URL-mønstre og koblinger til verk. [Hurtigoppslaget](../wiki/Modul/WikidataKjerne/kilde.lua#L275-L305) har forrang foran P1630 og P9073. README og vedlikeholderguiden beskriver dette som helt dynamisk. Skill lokale prioriteringer fra kopierte metadata og kontroller mønstrene mot Wikidata ved oppdatering.

## Testgrunnlag og rekkefølge

På `main` besto 99 av 99 tester. På endringsgrenen besto 104 av 105 i to fulle kjøringer. TemplateData var synkronisert. Bare [tidsgrensen for en innholdsrik biografi](../tests/test_infoboks_motor.py#L144-L148) feilet. I 30 enkeltkjøringer med nytt testmiljø per gang var medianen 28,2 ms og spennet 14,6–131,4 ms. 19 kjøringer overskred grensen på 25 ms. Alle registrerte 95 Wikibase-kall. [Tidtakingen](../harness/scribunto.py#L1115-L1121) inkluderer modullasting og kall mellom Lua og Python.

Bruk faste grenser for oppslag og forbudte tilgangstyper i vanlige tester. Rapporter kjøretid separat med gjentatte målinger og samme maskinoppsett. Ordførerprøvene ga 144 registrerte kall for Haram, 108 for Brønnøy og 97 for Asker. Dette er sammenligningstall i simulatoren. Kontroller kostnadene på en forhåndsvisningsside i MediaWiki før større lister tas i bruk.

**Foreslått rekkefølge**

1. Legg inn små regresjonstester for de fire funnene. Rett reservetitler og lesing av datasider. Avklar omfanget av kildekrav og delområder med redaksjonen.
2. Samle sammenligning og utvalg for P1082. Kontroller at dagens tester for referanser, konfliktmerking, kildekrav og oppslag fortsatt holder.
3. Prøv en ny språkversjon og én ny Listeria-liste. Bruk erfaringene til å fastsette hvilke grensesnitt som skal være stabile.
4. Kjør testene, TemplateData-kontrollen og kontrollen av demopakken automatisk ved endringer. Før videre distribusjon bør også lisens og kreditering av kopierte Wikipedia-moduler dokumenteres.

## Datoside som prøve på arkitekturen

**Anbefaling.** Behold Datoside som en egen visning ved siden av infoboks, tabell og brødtekst. Den viktigste oppgaven er å avgjøre hvilke utsagn som sammen beskriver en hendelse. En tabell kan vise enkelte seksjoner, men trenger ikke styre hele siden.

Vurderingen bygger på [diskusjonen på Torget](https://no.wikipedia.org/w/index.php?oldid=26110409#Datosider), [Modul:Datoside](https://no.wikipedia.org/w/index.php?oldid=26097252), [typeoppsettet](https://no.wikipedia.org/w/index.php?oldid=26097249), [kvalifikatorbehandlingen](https://no.wikipedia.org/w/index.php?oldid=26097250) og [spørringsmalen](https://no.wikipedia.org/w/index.php?oldid=26097246). Disse ligger på norsk Wikipedia. GitHub-prosjektet har foreløpig ingen kopi av Datoside. Jeg leste også seksjonsmodulene og prøvde utvalgte funksjoner fra Lua-koden lokalt med forenklede MediaWiki-kall.

### Hva som allerede fungerer

1. Spørringen finner elementer med artikkel på norsk Wikipedia og en dato med minst dagspresisjon. Den søker i både hovedverdier og kvalifikatorer, med enkelte avgrensninger. En person med to verv kan derfor ha flere aktuelle utsagn.
2. Listeria lagrer korte nøkler gruppert etter klasse. `Q11973135@P39:P580` betyr at en startdato er registrert på et verv. Nøkkelen peker på mulige utsagn og identifiserer ikke ett bestemt verv.
3. Lua leser utsagnene på nytt, hopper over foreldet rang og kontrollerer datoen. En lokal prøve med to samtidige tiltredelser, ett foreldet utsagn og ett fra dagen etter beholdt begge gyldige tiltredelsene. Bevar denne egenskapen ved overgang til felles kjerne.
4. Seksjonsmodulene lager blant annet hendelseskart, fødselslister og setninger om skifte av verv. For å si at noen «tok over for» en annen bruker modulen P1365 eller P1366. Sammenfallende datoer alene er utilstrekkelig belegg for den formuleringen.

### Tre nyttige prøvesider

| Side | Forekomster i datasiden | Unike kombinasjoner av element og egenskapssti | Unike elementer i uttrekket | Wikibase-elementer lastet i lagret sidevisning | Lua-tid |
|---|---:|---:|---:|---:|---:|
| [8. april 1940](https://no.wikipedia.org/wiki/8._april_1940) · [data](https://no.wikipedia.org/wiki/Mal:Datoside/data/1940-04-08) | 16 | 11 | 9 | 73 av 500 | 0,285 s |
| [10. april 1940](https://no.wikipedia.org/wiki/10._april_1940) · [data](https://no.wikipedia.org/wiki/Mal:Datoside/data/1940-04-10) | 17 | 15 | 14 | 101 av 500 | 0,426 s |
| [14. oktober 2021, brukerside](https://no.wikipedia.org/wiki/Bruker:Kjetil_r/14._oktober_2021) · [data](https://no.wikipedia.org/wiki/Mal:Datoside/data/2021-10-14) | 305 | 223 | 194 | 162 av 500 | 1,291 s |

De tre første tallkolonnene kommer fra datasidenes kildetekst og modulens `readData`. Samme element kan ha flere klasser. I det daværende formatet talte `antall` ulike elementer per klasse. I [Wikidataindeks v1](indeksformat.md) teller spørringen ulike nøkler per gruppe. De to siste kolonnene kommer fra MediaWikis «NewPP limit report» for de viste sidene. Sidene kan være mellomlagret på ulike tidspunkter. Enkelte kandidater filtreres bort før oppslag, mens klassehierarkier, steder og kilder kan føre til flere oppslag. Tallene kan derfor ikke brukes som en fast kostnad per hendelse.

### Hva bør endres først?

* **Bevar kildene når to utsagn blir én setning.** I en lokal prøve hadde både gammelt og nytt verv hver sin referanse. `firstRefs` ga bare kilden for det nye vervet i setningen «Q1 gikk fra Q2 til Q3». Behold alle bidragende utsagn frem til referansene er valgt, og fjern duplikater etterpå. Ved motstridende opplysninger er to enkle oppføringer tryggere enn én sikker formulering. Løs først problemet med reservetitler på tvers av personer i kjernen.
* **Skill mellom å nevne og å erstatte.** `collectLinks` leter i hele sidens kildetekst. En manuell lenke til et skip kan dermed fjerne alle automatiske oppføringer om skipet. På 8. april er MS «Rio de Janeiro» knyttet både til utfasing og forlis. La redaktøren velge hvilken oppføring en manuell tekst erstatter. Behold `utelat=Q…` for hele elementet, og bruk utsagns-ID ved flere treff på samme sti. Prøv også [19. februar 1983](https://no.wikipedia.org/wiki/Bruker:Ajarmund/19._februar_1983), der en skrevet innledning til hendelsene står sammen med maskinelt utvalgte idrettsbegivenheter.
* **Valider kalenderdatoer før navigasjon.** `parseDate` godtok 29. februar 2023. Måned 13 ga en Lua-feil i `shiftDay`. `isDate` hopper over fortegnet, slik at både +1940 og −1940 passet til samme dag i en isolert prøve. Avgrens først hvilke år og kalendere som støttes. Kontroller dag, måned, fortegn, presisjon og kalendermodell ved sammenligning. Gjør det tydelig om andre kalendere utelates eller konverteres.
* **Samle spørringen og følg med på oppdateringer.** 8. april bruker `{{Datoside/spørring}}` og `freq=7`. 10. april har en innebygd spørring og `freq=31`. Også 14. oktober har en innebygd spørring. Endringer i fellesmalen når derfor ikke automatisk alle tre. Sammenlign resultatene før overgang. En slettet dato fanges ved ny lesing av utsagnet, mens en ny kandidat vanligvis må vente på neste botoppdatering.
* **Unngå unødvendig kort mellomlagring.** Alle tre visningene oppgir `os.date` i Datoside som grunn til forkortet levetid i hurtigbufferen. Den brukes for å velge «var», «er» eller «blir». Prøv en tidsuavhengig innledning på historiske sider og mål effekten før en større utrulling. Det er ikke målt hvor ofte sidene faktisk bygges på nytt.
* **Oppdater malveiledningen.** [Mal:Datoside](https://no.wikipedia.org/wiki/Mal:Datoside) lister ikke alle de manuelle seksjonsparametrene i typeoppsettet. Ta med `tiltredelser`, `priser` og `milepæler`, og vis hva en manuell lenke under én seksjon gjør med treff i andre seksjoner.

### Hva deler vi med resten av prosjektet?

| Del | Felles ansvar | Ansvar i Datoside |
|---|---|---|
| Dataside | Hente side, kjenne igjen avtalt radmal, validere felt, melde feil og registrere oppdatering | Tolke klasse og nøkkel som `Q…@P…:P…` og slå sammen klassetreff |
| Utsagn | Hente ikke-foreldede utsagn, lese alle aktuelle kvalifikatorer, kontrollere dato og beholde ID-er | Velge seksjon, håndtere tidligere og nye verv og samle hendelser |
| Presentasjon | Lenker, språkmerking, tall, dato, alder, kildevurdering og fotnoter | Innledning, manuelle bidrag, rekkefølge, navigasjon, kart og lokale avislenker |

En hensiktsmessig felles enhet er et treff med element-ID, hovedegenskap, eventuell kvalifikatoregenskap, det opprinnelige utsagnet og samsvarende datoverdi. En hendelse kan ha flere treff. Behold klassehierarkiet og grensene for oppslag i Datoside så lenge det bare er denne visningen som bruker dem. Bytt ut den faste nettstedsadressen i SPARQL ved installasjon på andre språkversjoner. La språkversjonen velge lokale artikkelkrav, tittelmønstre og hvilke hendelser som skal vises.

### Forslag til avgrenset forsøk på Wikipedia

Torget-diskusjonen berører både vedlikeholdsbyrde, lesernytte, redaksjonell kontroll og datolenking. Det er separate beslutninger. Prøv først de tre sidene ovenfor og en dag med få treff. Be en redaktør rette én oppføring uten å miste andre hendelser, og sjekk resultatet etter neste botoppdatering. Registrer tapte referanser, gjentakelser, feil datoer og språk på beskrivelser. Se spesielt på publiseringsdato per land for verk og premierer.

Behold dagens mal med manuelle tillegg i forsøket. For lenking kan [dato.lua](../wiki/Modul/WikidataKjerne/dato.lua#L102-L115) allerede prøve `spesifikk_hvis_finnes` for fullstendige datoer. Denne innstillingen gjelder alle eksisterende datosider der den brukes. For et forsøk **bare på 10. april 1940** trengs et eget datofilter eller en avgrenset forhåndsvisning. Mål potensielle inngående lenker på et utvalg biografier før en eventuell felles endring. En teknisk vellykket prøve avgjør ikke i seg selv om alle datoer bør ha artikler eller lenkes fra infobokser.
