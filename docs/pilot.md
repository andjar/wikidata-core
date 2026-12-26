# Prøvedrift og tilbakeføring

Versjon 0.2.0a1 er klar til å prøves på en egen testwiki. Før malene kan tas i bruk på Wikipedia, gjenstår det å prøve dem sammen med bidragsytere, avtale kjøring av ListeriaBot og avklare bruken med nettsamfunnet. Navnene i eksemplene er forslag.

## 1. Installer pakken på en testwiki

Følg [oppsettet i README](../README.md#quickstart) og kjør kontrollene der. Denne kommandoen lager en zip-fil med sidene du trenger.

```sh
python tools/bundle.py --out reports/pilot.zip
```

Pakk ut filen og åpne `manifest.json`. Der står sidetittel, filnavn, innholdsmodell og kontrollsum (SHA-256) for hver side. Numrene viser til filene i pakken. Følg trinnene nedenfor når du oppretter sidene. Bytt ut `<QID>` med nummeret til elementet, `<PID>` med egenskapen og `<YYYY-MM-DD>` med en dato på formen ÅÅÅÅ-MM-DD.

### Sjekk hva som finnes på wikien fra før

* Du trenger utvidelsene Scribunto, Wikibase Client, Cite, TemplateStyles og TemplateData. Kart krever også Kartographer.
* Sjekk at malene Referanser og Dokumentasjon finnes, og at wikien har malene for flagg, medaljer og rødlistestatus hvis du skal prøve disse funksjonene.
* Skal ListeriaBot oppdatere listene, trenger du malene Wikidata list og Wikidata list end. Du kan [skrive en rad selv](oppskrifter.md#lag-en-bibliografi-med-en-dataside) mens du venter på en avtale med den som driver boten.

**Pass på delte moduler.** `tools/export_nowiki_demo.py` prefikser bare `Infoboks` → `InfoboksV2` som standard; `Datoside`, `Datoside/*` og `Mal:Datoside` beholder sine vanlige navn, og de øvrige kjernemodulene deler titler med `Modul:WikidataKjerne`. Prøv alltid med `--dry-run` eller på en egen wiki først.

### Synkroniser med `tools/sync_nowiki.py`

For kontrollert oppdatering mot `no.wikipedia.org` via MediaWiki Action API:

```sh
python tools/sync_nowiki.py --rebuild
NOWIKI_USER="DittNavn@sync" NOWIKI_PASSWORD="…" python tools/sync_nowiki.py --apply --only "Modul:Datoside*" "Mal:Datoside"
```

Standard er `--dry-run` som viser planlagte opprettelser, oppdateringer og unified diffs uten å lagre. `--apply` bruker `Spesial:Botpassord` fra miljøvariabler, har en fast tillatelsesliste som blokkerer live `Infoboks` uten prefiks, og sjekker `baserevid` mot `.sync_state.json` for å unngå overskriving av andres endringer.

### Opprett sidene

1. Legg inn JSON-filene med innholdsmodellen `json` og stilarket med `sanitized-css`.
2. Legg inn Lua-modulene med innholdsmodellen `Scribunto`. Begynn med WikidataKjerne og undermodulene. Følg deretter rekkefølgen i `manifest.json`. Kopier sidetitlene derfra, også når de inneholder ø eller understrek.
3. Legg inn radmaler og eventuelle datasider før de øvrige malene, dokumentasjonssidene og hjelpesiden. Ta vare på kildehistorikken og [oppgi hvem som har laget innholdet](../ATTRIBUTION.md). Sjekk lisensvilkårene og de lokale reglene før videre bruk.
4. Gå gjennom [oppskriftene](oppskrifter.md). Sjekk hjelpetekstene i det visuelle redigeringsverktøyet. Åpne kildene, prøv redigeringslenkene og sorter tabellene. Sjekk leserekkefølgen på en smal skjerm, i mørk modus og på utskrift.
5. Se i forhåndsvisningen hvor mye tid og minne som går med til å bygge sidene. Sammenlign med grensene på testwikien.

## 2. Prøv lister som ListeriaBot oppdaterer

Bruk [sidenavnene og malene for v1](indeksformat.md#sett-opp-en-side-for-listeriabot) på testwikien. Har du prøvd versjonen med to tellinger, må du oppdatere spørringene, radmalen og Lua-modulene. La boten lage nye rader før du prøver artiklene. Ta vare på de gamle sidene og revisjonsnumrene for moduler, maler, spørringer og artikler. Prøv først `data=` i en kopi av artikkelen. Prøv så uten parameteren for å kontrollere at malen velger riktig side.

Sjekk manuelle tillegg på datosidene. En lenke skjuler ikke lenger automatiske treff. Bruk `utelat_hendelse` for å fjerne en dobbeltføring.

Avtal hvem som kan endre søket, hvem som sjekker botloggen og vedlikeholdskategoriene, og hvem som kan rulle tilbake. Noter nettsted, hvilken del av Wikidata som er med, kalender, tidsrom og kildekrav. Kontroller hvilken tjeneste `wdqs-v2` viser til på testwikien. Ved prøving mot norsk Wikipedia må datospørringen bruke `https://no.wikipedia.org/` selv om testwikien har et annet navn.

| Prøve | Dette skal du se etter |
| --- | --- |
| 8.–10. april 1940, 14. oktober 2021 og 18. februar / 1. mars 1700 | Sammenlign tekst og kilder for hver hendelse. Sjekk juliansk dato før `1700-03-01`, `(jul.)`/`(greg.)`-merking i overgangsperioden (1582–1918), ISO-ukenummer fra 1973, norske helligdager og primstav, to verv samme dag, ett manuelt tillegg og ett utelatt utsagn. |
| Manchester United og Norges statsminister | Sjekk én dag, begge ender av en periode og to perioder for samme person. Pass på at draktnummer og kilder følger riktig periode. |
| Bibliografi | Ibsens verk skal være de samme i tabell og punktliste. Prøv også Einstein og sjekk om vitenskapelige artikler faller utenfor søket. |
| Feil og tomme svar | Prøv et søk uten treff, en manglende side, feil dato, én bortfalt nøkkel og en utløpt frist. Sjekk hva leseren ser, hvilke varsler redaktøren får og hvilke kategorier siden havner i. |
| Belastning | Prøv 194, 450 og 600 kandidater med referanser. Les av hele artikkelens parserrapport for kostbare kall, størrelse etter malutvidelse, Lua-tid, minne og elementtilgang der den oppgis. Prøv så separate artikler. |

I [den lokale belastningsprøven](../tests/test_indeks_v1.py) kom alle navn og kilder med ved 194 og 450 kandidater. To datasider med 300 kandidater hver i samme artikkel overskred testmiljøets grense på 500 ulike elementer. Hver halvdel fungerte i en egen artikkel. Denne grensen er satt i testprogrammet. Mål på wikien før dere velger største tillatte liste, og la det være plass til andre maler på siden.

Kjør én oppdatering der listen endrer seg og én der den blir uendret. Be fem bidragsytere uten Lua-erfaring bytte visning og rette et enkelt treff. Målet er at minst fire av fem klarer begge deler uten hjelp.

**Prøv tilbakeføring.** Gjenopprett revisjonene av artikler, maler, moduler, spørringer og datasider som hører sammen. En gammel dataside kan ikke leses av den nye modulen. Sjekk manuell tekst, fotnoter og lenker mot utgangspunktet. Stans utvidelsen ved uforklarte utelatelser, tap av kilder eller brudd på ressursgrensene.

### Kontroller at boten finner de riktige elementene

Fyll inn variablene i spørringen og prøv den i [Wikidata Query Service](https://query.wikidata.org/). Sjekk deretter at boten bruker riktig sidenavn og nettsted når den leser `SUBPAGENAME`, `SERVERNAME` og malene på testwikien. Oppgi element, dato og nettsted direkte hvis det trengs.

Boten må skrive én rad om gangen med navngitte parametre. Verdiene kan ikke inneholde andre malkall. Eksempelmalene ber om oppdatering hver sjuende dag. Avtal med den som driver boten, når den faktisk skal kjøre.

Etter to vellykkede oppdateringer kan du sammenligne resultatene. Her er et eksempel på en rad der samme person forekommer to ganger.

```wikitext
{{Wikidataindeks/v1|type=hendelser|gruppe=Q5|dato=2021-10-14|antall=2|liste=Q11973135@P39:P580 Q11973135@P39:P582}}
```

Her gjelder begge nøklene samme person. Den ene viser til en tiltredelse, den andre til en avgang. Derfor gir spørringen `antall=2`. ListeriaBot fyller ut feltet på nytt hver gang den kjører. Kontroller at tallet stemmer med listen fra samme kjøring. Det kan ha endret seg siden sist.

Et tomt søk skal gi en rad med `antall=0`. En side som mangler eller ikke har lesbare rader, gir feilmelding. Finn årsaken før du går videre.

### Følg med mellom oppdateringene

* **Nye og endrede opplysninger.** Hver gang MediaWiki bygger siden, sjekker modulen opplysningene i listen mot Wikidata. Et verk kan derfor forsvinne fra bibliografien straks forfatteren er rettet. Et nytt verk kommer først med når boten har funnet det.
* **Forsinkede oppdateringer.** Noter hvilken sideversjon du har kontrollert, når boten sist fullførte, og om sider mangler eller har endret seg uventet. Med `gyldig_til=ÅÅÅÅ-MM-DD` får du et varsel etter denne datoen. Eksemplene setter ingen slik frist. Sjekk derfor også at boten faktisk kjører.
* **Store lister.** Del spørringen i deler som ikke overlapper. Oppgi hele sidetitler i `data=Mal:Del A,Mal:Del B` og angi gruppen i hver spørring. Viser du alle delene på samme side, må modulen fremdeles slå opp like mange elementer. Begrens hvor mye du viser om gangen hvis du nærmer deg grensene på wikien. Bygningslisten kan undersøke inntil 50 ekstra klasser per tabell. Se etter varsler om ufullstendige resultater.

### Prøv flere datoer

Prøv 8.–10. april 1940, 19. februar 1983 og 14. oktober 2021. Når én person overtar et verv etter en annen, sjekk at kildene til både avgangen og tiltredelsen er med. Se også etter riktig utgivelsesland og prøv å erstatte én hendelse med egen tekst.

Prøv en dato uten treff og en dato der en opplysning er fjernet fra Wikidata. Sammenlign gammel og ny visning etter neste oppdatering. Se også [diskusjonen på Torget](https://no.wikipedia.org/wiki/Wikipedia:Torget#Datosider) om lenker og hvilke hendelser som hører hjemme på en datoside.

## 3. Prøv en ny versjon av en eksisterende infoboks

### Hva må vi undersøke først?

I [48 av de 60 artiklene vi undersøkte](../reports/parameter-audit.json) var minst én parameter fylt ut uten at navnet sto i den nye malens TemplateData. Alle de 30 kommuneartiklene brukte `altkart`, som det nye kommuneskjemaet ser bort fra. Flere biografier brukte nummererte verv.

[Artiklene](../tools/pilot.txt) ble valgt for å prøve bestemte maler. Vi undersøkte bare den første infoboksen utenfor andre maler i hver artikkel og valgte skjema etter malnavnet. For å avgjøre om en opplysning faktisk blir borte, må vi se på den ferdige siden.

Du kan gjenta undersøkelsen med disse kommandoene.

```sh
python -m pip install "mwparserfromhell>=0.6.6"
python tools/audit_templates.py --out reports/live-parameters.json
```

Skriptet leser offentlig wikitekst og lagrer parameternavn, antall og tidspunkt for siste endring. Se etter feilmeldinger og manglende treff. Sjekk også alternative parameternavn, plassholdere, kategorier, kart og kilder.

### Behold en vei tilbake

1. Avtal hvem som har ansvar for malen. Ta vare på revisjonsnummeret til hver side du skal endre. Lag en fungerende kopi av den gamle malen med alle modulene og malene den trenger. Sjekk at kopien ikke kaller prøvemalen.
2. Lag en [prøvemal](../wiki/Mal/Infoboks_prove.wikitext). Skriv navnet på kopien i `gammel`. La `aktiv=nei` stå mens du sammenligner sidene. Før bare opp parametre du allerede har kontrollert i `tillatt`.
3. Prøv `aktiv=ja` i sandkassen. Hver utfylt parameter må stå både i `tillatt` og i skjemaets TemplateData. Et gyldig skjema kan også brukes når alle feltene er tomme. Hvis et felt er ukjent, to navn viser til samme felt eller skjemaet er ugyldig, går prøvemalen tilbake til den gamle malen. Prøv med `altkart`, `verv6`, egne fotnoter og tomme felt.
4. Sammenlign begge versjoner av alle 60 artiklene. Noter hvilke opplysninger som mangler eller har byttet plass. Sjekk kilder, kategorier og kart. Mål hvor lang tid Lua bruker og hvor mange elementer som lastes.

**Hvis noe går galt**, sett `aktiv=nei`. Det automatiske valget av mal skjer før infoboksen bygges. Det fanger derfor ikke opp feil som oppstår underveis. Ved feil i delte moduler må du også gjenopprette de lagrede versjonene i motsatt rekkefølge av endringene.

### La bidragsytere prøve selv

Be fem bidragsytere lage en variant av en mal, fylle ut et felt selv og rette en hendelse på en datoside uten å skrive Lua. Et mulig mål er at fire av fem klarer det uten hjelp. Noter hvor de står fast, juster veiledningen og prøv igjen.

Hvis det er enighet om å gå videre, begynn med én mal på noen få sider. Sjekk resultatet etter ett døgn, etter neste oppdatering fra boten og deretter hver uke i 30 dager. Stans forsøket hvis egne opplysninger forsvinner, kilder eller datoer blir feil, boten gir uventede resultater eller MediaWiki melder feil. Legg fram sammenligningen og erfaringene fra forsøket før det tas stilling til en ny standard.
