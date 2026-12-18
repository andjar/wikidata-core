# Prøvedrift og tilbakeføring

Versjon 0.2.0a1 er klar til å prøves på en egen testwiki. Før malene kan tas i bruk på Wikipedia, gjenstår det å prøve dem sammen med bidragsytere, avtale kjøring av ListeriaBot og avklare bruken med nettsamfunnet. Navnene i eksemplene er forslag.

## 1. Installer pakken på en testwiki

Følg [oppsettet i README](../README.md#quickstart) og kjør kontrollene der. Denne kommandoen lager en zip-fil med sidene du trenger.

```sh
python tools/bundle.py --out reports/pilot.zip
```

Pakk ut filen og åpne `manifest.json`. Der står sidetittel, filnavn, innholdsmodell og kontrollsum (SHA-256) for hver side. Tallene først i filnavnene viser hvilken rekkefølge du skal opprette sidene i. Bytt ut `<QID>` med nummeret til elementet. Bruk datoer på formen ÅÅÅÅ-MM-DD for `<YYYY-MM-DD>`, `<FRA>` og `<TIL>`.

### Sjekk hva som finnes på wikien fra før

* Du trenger utvidelsene Scribunto, Wikibase Client, Cite, TemplateStyles og TemplateData. Kart krever også Kartographer.
* Sjekk at malene Referanser og Dokumentasjon finnes, og at wikien har malene for flagg, medaljer og rødlistestatus hvis du skal prøve disse funksjonene.
* Skal ListeriaBot oppdatere listene, trenger du malene Wikidata list og Wikidata list end. Du kan [skrive en rad selv](oppskrifter.md#lag-en-bibliografi-med-en-dataside) mens du venter på en avtale med den som driver boten.

**Pass på delte moduler.** Også den mindre demopakken InfoboksV2 bruker navnet «Modul:WikidataKjerne». Installer den på en egen wiki så du unngår å overskrive moduler som andre maler bruker.

### Opprett sidene

1. Legg inn JSON-filene med innholdsmodellen `json` og stilarket med `sanitized-css`.
2. Legg inn Lua-modulene med innholdsmodellen `Scribunto`. Begynn med WikidataKjerne og undermodulene. Følg deretter rekkefølgen i `manifest.json`. Kopier sidetitlene derfra, også når de inneholder ø eller understrek.
3. Legg inn radmaler og eventuelle datasider før de øvrige malene, dokumentasjonssidene og hjelpesiden. Ta vare på kildehistorikken og [oppgi hvem som har laget innholdet](../ATTRIBUTION.md). Sjekk lisensvilkårene og de lokale reglene før videre bruk.
4. Gå gjennom [oppskriftene](oppskrifter.md). Sjekk hjelpetekstene i det visuelle redigeringsverktøyet. Åpne kildene, prøv redigeringslenkene og sorter tabellene. Sjekk leserekkefølgen på en smal skjerm, i mørk modus og på utskrift.
5. Se i forhåndsvisningen hvor mye tid og minne som går med til å bygge sidene. Sammenlign med grensene på testwikien.

## 2. Prøv lister som ListeriaBot oppdaterer

I forsøket lagrer boten en kort liste med numre på elementer og egenskaper. Denne listen kalles en indeks. Vi beholder dagens formater for Datoside og Ordførerliste mens vi undersøker om flere maler kan bruke samme type indeks.

| Bruksområde | Mal for datasiden | Eksempel på målside |
|---|---|---|
| Verk av en forfatter | [P50](../wiki/Mal/Wikidataindeks_P50.wikitext) | `Mal:Wikidataindeks/P50/Q36661` |
| Bygninger | [P131](../wiki/Mal/Wikidataindeks_P131.wikitext) | `Mal:Wikidataindeks/P131/Q5245991` |
| Utgaver | [P629](../wiki/Mal/Wikidataindeks_P629.wikitext) | `Mal:Wikidataindeks/P629/Q669694` |
| Dato | [Dataside](../wiki/Mal/Datoside_data.wikitext) og [spørring](../wiki/Mal/Datoside_sporring.wikitext) | `Mal:Datoside/data/1940-04-10` |


### Prøv v1 ved siden av den gamle listen

Bruk [sidenavnene og malene for v1](indeksformat.md#sett-opp-en-side-for-listeriabot) på egne undersider. Behold de gamle listene og manuelt vedlikeholdte artiklene under hele forsøket. Pek en kopi av artikkelen til den nye listen med `data=`. Noter hvilken revisjon av malen, spørringen og datasiden som hører sammen.

Avtal hvem som kan endre søket, hvem som sjekker botloggen og vedlikeholdskategoriene, og hvem som kan rulle tilbake. Noter nettsted, hvilken del av Wikidata som er med, kalender, tidsrom og kildekrav. Kontroller hvilken tjeneste `wdqs-v2` viser til på testwikien. Ved prøving mot norsk Wikipedia må datospørringen bruke `https://no.wikipedia.org/` selv om testwikien har et annet navn.

| Prøve | Dette skal du se etter |
| --- | --- |
| 8.–10. april 1940 og 14. oktober 2021 | Sammenlign tekst og kilder for hver hendelse. Prøv én juliansk dato, to verv samme dag, ett manuelt tillegg og ett utelatt utsagn. Forklar alle forskjeller. |
| Manchester United og Norges statsminister | Sjekk én dag, begge ender av en periode og to perioder for samme person. Pass på at draktnummer og kilder følger riktig periode. |
| Bibliografi | Ibsens verk skal være de samme i tabell og punktliste. Prøv også Einstein og sjekk om vitenskapelige artikler faller utenfor søket. |
| Feil og tomme svar | Prøv et søk uten treff, en manglende side, feil dato, én bortfalt nøkkel og en utløpt frist. Sjekk hva leseren ser, hvilke varsler redaktøren får og hvilke kategorier siden havner i. |
| Belastning | Prøv 194, 450 og 600 kandidater med referanser. Les av hele artikkelens parserrapport for kostbare kall, størrelse etter malutvidelse, Lua-tid, minne og elementtilgang der den oppgis. Prøv så separate artikler. |

I [den lokale belastningsprøven](../tests/test_indeks_v1.py) kom alle navn og kilder med ved 194 og 450 kandidater. To datasider med 300 kandidater hver i samme artikkel overskred testmiljøets grense på 500 ulike elementer. Hver halvdel fungerte i en egen artikkel. Denne grensen er satt i testprogrammet. Mål på wikien før dere velger største tillatte liste, og la det være plass til andre maler på siden.

Kjør én oppdatering der listen endrer seg og én der den blir uendret. Be fem bidragsytere uten Lua-erfaring bytte visning og rette et enkelt treff. Målet er at minst fire av fem klarer begge deler uten hjelp.

**Prøv tilbakeføring.** Gjenopprett den tidligere verdien av `data` eller fjern parameteren hvis malen brukte standardsiden. Hvis delte moduler er endret, gjenopprett også de lagrede revisjonene. Sjekk manuell tekst, fotnoter og lenker mot utgangspunktet. Stans utvidelsen ved uforklarte utelatelser, tap av kilder eller brudd på ressursgrensene.

### Kontroller at boten finner de riktige elementene

Fyll inn variablene i spørringen og prøv den i [Wikidata Query Service](https://query.wikidata.org/). Sjekk deretter at boten bruker riktig sidenavn og nettsted når den leser `SUBPAGENAME`, `SERVERNAME` og malene på testwikien. Oppgi element, dato og nettsted direkte hvis det trengs.

Boten må skrive én rad om gangen med navngitte parametre. Verdiene kan ikke inneholde andre malkall. Eksempelmalene ber om oppdatering hver sjuende dag. Avtal med den som driver boten, når den faktisk skal kjøre.

Etter to vellykkede oppdateringer kan du sammenligne resultatene. Her er et eksempel på en rad der samme person forekommer to ganger.

```wikitext
{{Datoside/radmal|kid=Q5|antall=1|liste=Q11973135@P39:P580 Q11973135@P39:P582}}
```

`antall=1` stemmer fordi begge oppføringene gjelder samme person. Den ene ber modulen undersøke når personen tiltrådte et verv, den andre når personen gikk av. Sjekk derfor både gruppen, antall ulike elementer på hver rad, hvilke egenskaper listen viser til, og hvilke hendelser som faktisk kommer med på siden.

En tom liste må ha `antall=0`. I v1 må den også ha `nokler=0`. En side som mangler eller ikke har lesbare rader, gir feilmelding. Finn årsaken før du går videre.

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
