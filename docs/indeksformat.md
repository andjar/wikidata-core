# Wikidataindeks v1 i praksis

Hvordan kan en artikkel om Henrik Ibsen vise hvilke verk han har skrevet? På Wikidata står forfatteren vanligvis på hvert verk. ListeriaBot kan finne verkene på forhånd og legge en kort liste på en egen wikiside. Vi kaller listen en **indeks**. Når Wikipedia bygger artikkelen, sjekker Lua hvilke verk som fremdeles har Ibsen som forfatter. Samme liste kan brukes i en tabell eller en punktliste.

**Du trenger ikke vite hvor mange treff søket vil gi.** Ved hver oppdatering teller spørringen de ulike nøklene i hver gruppe. ListeriaBot lagrer tallet i `antall` sammen med listen. Tallet kan endre seg fra gang til gang. Du skal verken fylle ut `antall` i artikkelen eller vedlikeholde tallet på datasiden.

**Før du begynner.** Malene i denne pakken leser bare v1. Lag nye datasider hvis du har prøvd et eldre format. Vi må fortsatt prøve oppdateringer med ListeriaBot på en testwiki. Se [prøveplanen](pilot.md).

## Prøv med ett verk uten å vente på boten

Forhåndsvis `{{Bibliografi|qid=Q36661|elementer=Q669694}}` i sandkassen. Malen slår opp *Et dukkehjem* og sjekker hvem som skrev det. Nå skal du flytte nummeret på verket til en egen side og bruke den i to maler.

1. Lag en underside på brukersiden din på testwikien. Gi den navnet «Verk».
2. Kopier hele eksempelraden og lagre. Den viser hva boten ville ha skrevet for ett verk.

```wikitext
{{Wikidataindeks/v1|type=relasjon|gruppe=Q36661|egenskap=P50|antall=1|liste=Q669694@P50}}
```

3. Lim inn følgende i en annen sandkasse. Bytt ut «Eksempel» med brukernavnet ditt.

```wikitext
{{Bibliografi|qid=Q36661|data=Bruker:Eksempel/Verk}}

{{Verk i punktliste|qid=Q36661|data=Bruker:Eksempel/Verk}}
{{Referanser}}
```

Begge visningene skal ta med *Et dukkehjem*. I artikkelen er det nok å vise til datasiden.

**Når trenger du en dataside?** Skal du bare vise forfatteren i infoboksen til *Et dukkehjem*, har du allerede riktig verk. Da holder det at siden er knyttet til verket, eller at du oppgir `qid=Q669694`. Kjenner du noen få kandidater til en [samling](samlinger.md), kan du skrive dem i `elementer`. En dataside er nyttig når du vil finne mange elementer som peker tilbake på det samme laget, vervet eller forfatterskapet.

## Hva betyr feltene på en rad?

En nøkkel forteller Lua hvor den skal lete. `Q475557@P730` viser til en egenskap ved et skip. `Q475557@P793:P585` peker på datoen (P585) for en hendelse (P793) i skipets historie. Dette er et kort utdrag for 8. april 1940.

```wikitext
{{Wikidataindeks/v1
|type=hendelser
|gruppe=Q852190
|dato=1940-04-08
|antall=2
|liste=Q475557@P730 Q475557@P793:P585
}}
```

Her står det `antall=2` fordi listen har to forskjellige nøkler for samme skip. Hvis én av dem faller bort når listen lagres, finner Lua bare én nøkkel og melder fra om feilen. Ved neste oppdatering kan søket godt gi bare én nøkkel. Da lagrer boten `antall=1`, og kontrollen går gjennom.

Antallet hendelser som vises i artikkelen, kan være et annet. Én nøkkel kan for eksempel gi flere treff hvis en person tiltrådte flere verv samme dag.

En lagliste avgrenser i stedet søket til én egenskap og ett lag. Her er et utdrag med én spiller.

```wikitext
{{Wikidataindeks/v1
|type=relasjon
|gruppe=Q18656
|egenskap=P54
|tidsregel=på_dato
|dato=2021-12-01
|antall=1
|liste=Q11571@P54
}}
```

| Felt | Hva må stå der? |
| --- | --- |
| `type` og `gruppe` | For `hendelser` er gruppen en klasse på Wikidata. For `relasjon` er gruppen elementet som utsagnet peker på. Bruk en Q-ID. |
| `egenskap` | Bare for `relasjon`. Bruk én P-ID. Hver nøkkel må ende på `@` og denne P-ID-en. |
| `dato`, `fra` og `til` | Bruk `ÅÅÅÅ-MM-DD`. Hendelser krever én dato. For en tidsavgrenset relasjon følger feltene [tidsregelen i oppskriften](samlinger.md#velg-tidspunkt-eller-tidsrom). |
| `tidsregel` | Bare for relasjoner. Utelat både regel og datoer dersom søket dekker alle perioder. |
| `antall` | ListeriaBot fyller automatisk inn antallet ulike nøkler i gruppens liste. Feltet er obligatorisk på datasiden og brukes bare til kontroll. |
| `liste` | Skill nøklene med mellomrom. Hver nøkkel må ha en egenskap. Bare hendelser kan ha en ekstra P-ID etter kolon. Unngå gjentakelser. |
| `gyldig_til` | Valgfri siste gyldige dag i UTC. Boten må få en egen rutine for å sette fristen. |

Bruk én rad per gruppe på hver side, og samme type, egenskap og tidsavgrensning på alle radene. Skriv navngitte parametre som ren tekst uten malkall. Malnavnet leses slik MediaWiki leser det: `{{wikidataindeks/v1|…}}` og `{{Mal:Wikidataindeks/v1|…}}` regnes som samme mal. En avgrenset indeks må ha samme tidsregel og datoer som malen. Lua kan snevre inn et bredere, udatert utvalg. Den kan aldri hente tilbake en kandidat som mangler i indeksen.

### Tom, skadet eller gammel?

* **Ingen kandidater.** Boten skal skrive en rad med `antall=0`. Da kan `liste` mangle. Et vellykket tomt datosøk gir en slik rad for Q35120. Denne gruppen tar også imot elementer uten kjent klasse.
* **Feil.** Manglende side, ukjent versjon, feil gruppe i en relasjon eller feil telling gir en feilmelding. Artikkelen havner i «Wikidataindekser med feil». Hvis én av flere sider svikter, stopper det automatiske utvalget. Manuell tekst på datosiden blir stående.
* **Fristen er passert.** Neste gang siden bygges, vises treffene fortsatt. Redaktøren får varsel i forhåndsvisningen og artikkelen havner i «Utdaterte Wikidataindekser». Eksempelspørringene setter ingen frist. Kontroller botloggen også når siste redigering er gammel.
* **Feil i søket.** Antallet kan stemme selv om en hel gruppe har falt ut. Sammenlign med eksempler du kjenner fra før.

## Sett opp en side for ListeriaBot

Installer [radmalen](../wiki/Mal/Wikidataindeks_v1.wikitext) som `Mal:Wikidataindeks/v1` og ønsket spørringsmal på `Mal:Wikidataindeks/v1/<type>/spørring` (for eksempel [datospørringen](../wiki/Mal/Wikidataindeks_v1_dato_sporring.wikitext) på `Mal:Wikidataindeks/v1/dato/spørring`). Kopier deretter den korte `{{Wikidata list}}`-koden til en ny side med navnet i tabellen. Spørringsmalene leser Q-ID eller dato fra sidetittelen (eller parameter 1).

| Kopier koden for | Eksempel på sidetittel |
| --- | --- |
| [Hendelser](../wiki/Mal/Wikidataindeks_v1_dato.wikitext) | `Mal:Wikidataindeks/v1/dato/1940-04-08` |
| [Merkedager (felles)](../wiki/Mal/Wikidataindeks_v1_merkedager.wikitext) | `Mal:Wikidataindeks/v1/merkedager` |
| [Lag](../wiki/Mal/Wikidataindeks_v1_P54.wikitext) | `Mal:Wikidataindeks/v1/P54/Q18656` |
| [Alle verv i en klasse](../wiki/Mal/Wikidataindeks_v1_P39_klasse.wikitext) | `Mal:Wikidataindeks/v1/P39/klasse/Q87008012` |
| [Generell klasseindeks](../wiki/Mal/Wikidataindeks_v1_klasse.wikitext) | `Mal:Wikidataindeks/v1/<PID>/klasse/<QID>` |
| [Verk](../wiki/Mal/Wikidataindeks_v1_P50.wikitext) | `Mal:Wikidataindeks/v1/P50/Q36661` |
| [Utgaver](../wiki/Mal/Wikidataindeks_v1_P629.wikitext) | `Mal:Wikidataindeks/v1/P629/Q669694` |
| [Bygninger](../wiki/Mal/Wikidataindeks_v1_P131.wikitext) | `Mal:Wikidataindeks/v1/P131/Q5245991` |

Når boten har skrevet radene, finner disse malene selv fram til sidene i tabellen.

```wikitext
{{Datoside|dato=1940-04-08}}
{{Lagspillere|qid=Q18656|dato=2021-12-01}}
{{Innehavere av verv|qid=Q2334076|fra=2000-01-01|til=2014-01-01}}
{{Bibliografi|qid=Q36661}}
{{Utgivelser etter år|qid=Q669694}}
```

### Én side for mange verv

Vervsiden over gjelder ett verv i ett tidsrom. Vil du heller ha én side for alle verv av samme slag, slik `Mal:Ordførerliste/data` har for alle kommuner, bruker du spørringen for **alle verv i en klasse**. Siste del av sidetittelen er klassen som vervene er forekomst av (P31). `Mal:Wikidataindeks/v1/P39/klasse/Q87008012` gir én rad per ordførerverv i Norge, med alle som har hatt vervet. En prøve i desember 2026 ga 531 verv og 4 774 utsagn, omtrent 100 kB tekst. Grensen for en side er 2 MB.

Radene har ingen tidsregel og ingen datoer. Lua leser bare gruppen for vervet i artikkelen, slår opp periodene på Wikidata og filtrerer selv. Derfor kan samme side brukes både med og uten tidsrom:

```wikitext
{{Innehavere av verv|qid=Q65588825}}
{{Innehavere av verv|qid=Q65588825|fra=1990-01-01|til=2010-12-31}}
```

Uten `data=` leter malen først etter siden for nøyaktig samme tidsrom. Finnes den ikke, prøver den `…/P39/klasse/<klasse>` for hver klasse vervet er forekomst av (høyst tre). Du kan også peke på siden direkte med `data=`. Mangler vervet på klassesiden, får du feilmeldingen «mangler ønsket gruppe». Da har boten ikke oppdatert siden ennå, eller vervet mangler P31.

Ordførerlisten på kommuneartiklene (`{{#invoke:Tabell/motor|vis|ordførere}}`) leser den samme siden. Den finner vervet via kommunens P1313 og viser samme tabell som med `Mal:Ordførerliste/data`.

Prisen er at hver artikkel leser hele siden. Det koster litt tid, slik det gjør med ordførerlisten i dag. Blir siden for stor, kan du dele spørringen, for eksempel etter fylke, og oppgi begge sidene i `data=A,B`. Hver gruppe skal da stå på bare én av sidene, men det holder at den står på én av dem. Til veldig store grupper, som alle spillere i en stor klubb gjennom tidene, passer de daterte sidene bedre: der gjør boten datofiltreringen, og hver side blir liten.

Spørringen er ikke kjørt av boten ennå. Prøv den på en testwiki før du tar den i bruk.

Med `data=` kan du velge en annen side. Med bare `elementer=` slipper du oppslag på datasiden. Bruker du begge, kommer de ekstra elementene i tillegg til dem fra listen. I en egen samling uten en passende standardspørring må du oppgi minst én av dem.

### Hva kan falle utenfor søket?

* **Datoer.** Spørringen krever en artikkellenke til nettstedet i `SERVERNAME`, minst dagspresisjon og enten gregoriansk (`Q1985727`) eller juliansk (`Q1985786`) kalender. På en testwiki uten egne artikkellenker må du sette nettstedet du vil undersøke i spørringen, for eksempel `https://no.wikipedia.org/`. En del egenskaper er utelatt for å begrense støy, blant annet land og naboområder. Datoside velger hvilke hendelser som hører hjemme i hver seksjon og merker avvikende kalender med `(jul.)`/`(greg.)` i overgangsperioden 1582–1918.
* **Lag og verv.** Standardspørringene (`P54/<QID>`, `P39/klasse/<QID>`, `<PID>/klasse/<QID>`) er udaterte, slik at Lua filtrerer datoer og perioder. En egendefinert datobegrenset spørring som krever registrert start og slutt vil utelate pågående medlemskap med manglende sluttdato. Lagtilhørighet dokumenterer ikke uttak til et mesterskap.

  Bruker malen `åpen_slutt=ja`, må spørringen også ta med utsagn der sluttdatoen er «ingen verdi». Bytt ut kravet til `pqv:P582` og de to siste filtrene med dette. Varianten er ikke prøvd i spørretjenesten ennå. Prøv den med en kjent pågående periode før du tar den i bruk.

  ```sparql
  OPTIONAL {
    ?utsagn pqv:P582 ?b .
    ?b wikibase:timeValue ?slutt ; wikibase:timePrecision ?ep ; wikibase:timeCalendarModel wd:Q1985727 .
  }
  BIND(EXISTS { ?utsagn a wdno:P582 } AS ?aapen)
  FILTER(?sp >= 9 && (?aapen || ?ep >= 9))
  FILTER(?start <= ?siste || (?sp < 11 && YEAR(?start) = YEAR(?siste)))
  FILTER(?aapen || ?slutt >= ?forste || (?ep < 11 && YEAR(?slutt) = YEAR(?forste)))
  ```
* **Verk.** P50-søket bruker beste rang og utelater utgaver med P629. Det finner ikke navn som bare er oppgitt som tekst (P2093). Vitenskapelige artikler kan ligge i en [egen del av spørretjenesten](https://www.wikidata.org/wiki/Wikidata:SPARQL_query_service/WDQS_graph_split). Oppgi hvilken del som ble brukt. Kontroller dekningen før du kaller en bibliografi fullstendig.
* **Utgaver.** P629-søket tar med utgaver som viser direkte til verket med beste rang. En prøve med *Et dukkehjem* ga 17 kandidater. Antallet kan endre seg.
* **Bygninger.** P131-søket krever en direkte tilknytning til området og en klasse (P31) som er bygning (Q41176) eller en underklasse. Søket følger underklasser via P279, men går ikke ned i underområder. Prøven for Oslo ga 831 kandidater. Begynn med et mindre område, eller del søket etter et tydelig kriterium og vis delene i hver sin artikkel. Prøv én bygning med `{{Bygninger i kommune|qid=Q5245991|elementer=Q43280}}`.

Alle seks eksemplene ber boten bruke `wdqs-v2`. Kontroller hvilken del av Wikidata tjenesten dekker på den aktuelle wikien. Prøvene for utgaver og bygninger brukte den offentlige spørretjenesten og etterlignet måten boten skriver radene på.

### Tilpass en spørring

Begynn med en kjent gruppe og et eksempel der du vet hva svaret skal bli. Bruk `p:` og `ps:` når historiske utsagn med normal rang skal med. Velg bort foreldede utsagn. Sjekk start og slutt på **samme utsagn**. I lag- og vervseksemplene leser `pqv:` både dato, kalender og presisjon. Ved grov presisjon slipper vi gjennom flere kandidater i grenseåret. Lua prøver deretter om alle mulige, kronologisk gyldige datoer gir samme svar.

Lag én streng `?par` per nøkkel. Beregn `(COUNT(DISTINCT ?par) AS ?antall)` og lag listen med `GROUP_CONCAT` og `DISTINCT` fra samme variabel. Behold en gruppe også når ingen kandidater passer. Kontroller at `columns`, `row_template=Wikidataindeks/v1` og `skip_table=true` gir riktige navn i den lagrede wikiteksten. Rekkefølgen fra `GROUP_CONCAT` kan variere. Velg sortering i malen når rekkefølgen betyr noe.

Spørringen står på datasiden, slik at andre kan lese og endre den. Lua genererer ingen SPARQL. Hvis du bruker en språkmodell til førsteutkastet, gi den et fungerende eksempel og be om en forklaring på hvilke kandidater søket kan miste. Prøv alltid både en kjent periode, en grensedato og et tomt resultat i [spørretjenesten](https://query.wikidata.org/) og med boten.
