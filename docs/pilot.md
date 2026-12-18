# Prøvedrift og tilbakeføring

**Status for 0.2.0a1:** Koden og prøvedataene ligger i Git. Det som gjenstår, er forsøk på en installert wiki, avtale med botoperatør, test med redaktører og godkjenning på Wikipedia. Ingen av målnavnene er reservert.

Denne planen beskriver tre ting: hvordan du installerer pakken på en isolert wiki, hvordan de kompakte indeksene prøves ut, og hvordan en eksisterende infoboks kan flyttes over kontrollert – med en sikker vei tilbake.

## 1. Installer først på en isolert wiki

1. **Bygg pakken.** Kjør kontrollene i README og deretter `python tools/bundle.py --out reports/pilot.zip`. Pakk ut og les `manifest.json`. Den viser sidetittel, fil, innholdsmodell og SHA-256 for hver side. Tallene foran filnavnene angir installasjonsrekkefølgen. Bytt ut plassholderne `<QID>` og `<YYYY-MM-DD>` med faktiske verdier.
2. **Kontroller utvidelser og avhengigheter.**
   * Påkrevd: Scribunto, Wikibase Client, Cite, TemplateStyles og TemplateData. Kart krever i tillegg Kartographer.
   * Lokale maler som må finnes: Referanser, Dokumentasjon, flagg, medaljer og rødliste.
   * Datasider med bot krever malene Wikidata list og Wikidata list end og en avtalt kjøring av ListeriaBot. Bruk håndskrevne prøverader til dette er på plass.
3. **Legg inn modulene.** Begynn med JSON-sidene (innholdsmodell JSON) og stilarket (sanitized-css). Legg deretter inn alle modulene med innholdsmodell Scribunto, i denne rekkefølgen: WikidataKjerne med undermoduler, så Infoboks, Tabell, Datoside, medaljer og inngangsmoduler. Bruk nøyaktig de navnene som står i manifestet, også der de inneholder ø eller understrek. Installer alle avhengigheter før du tester.
4. **Legg inn malene.** Først radmaler og eventuelle datasider, deretter vanlige maler, dokumentasjon og hjelpesiden. Kontroller TemplateData i VisualEditor. Bevar kildehistorikk og kreditering ved kopiering (se [ATTRIBUTION.md](../ATTRIBUTION.md)), og avklar lisenser og lokale regler før pakken spres videre.
5. **Prøv.** Gå gjennom [oppskriftene](oppskrifter.md). Kontroller kildelenker, redigeringslenker, sortering, leserekkefølge, smal skjerm, mørk modus og utskrift. Sammenlign med forventet resultat og åpne kildene. Mål de faktiske parsergrensene i forhåndsvisningen.

> **Merk:** Det avgrensede InfoboksV2-uttrekket bruker de samme kjernenavnene som de ordinære modulene. Installer det derfor ikke på en wiki der en annen versjon av `Modul:WikidataKjerne` allerede er i bruk.

## 2. Prøv kompakte indekser

Det kompakte indeksformatet er en kandidat til en senere standard. Behold de eksisterende formatene for Datoside og Ordførerliste mens forsøket pågår.

| Bruksområde | Mal for datasiden | Eksempel på målside |
|---|---|---|
| Forfatterverk | [P50](../wiki/Mal/Wikidataindeks_P50.wikitext) | `Mal:Wikidataindeks/P50/Q36661` |
| Bygninger | [P131](../wiki/Mal/Wikidataindeks_P131.wikitext) | `Mal:Wikidataindeks/P131/Q5245991` |
| Utgaver | [P629](../wiki/Mal/Wikidataindeks_P629.wikitext) | `Mal:Wikidataindeks/P629/Q669694` |
| Dato | [Dataside](../wiki/Mal/Datoside_data.wikitext) og [spørring](../wiki/Mal/Datoside_sporring.wikitext) | `Mal:Datoside/data/1940-04-10` |

### Før første botkjøring

* Kjør spørringen med utfylte variabler i Query Service først.
* Kontroller at boten utvider `SUBPAGENAME`, `SERVERNAME` og maler riktig på testwikien. Oppgi element, dato og nettsted eksplisitt ved behov.
* Kontroller at resultatet skrives som flate, navngitte parametre med de avtalte radmalene.
* Eksemplene oppdateres hver sjuende dag. Bekreft faktisk kjøretidspunkt med botoperatøren.

### Etter to vellykkede kjøringer

* Kontroller gruppen og antall **ulike elementer per rad**. Et element kan ha flere stier. Sammenlign også unike nøkler og viste hendelser.
* En tom liste skal ha `antall=0`. Manglende side eller manglende rader gir feilmelding, og en feil må undersøkes før noe publiseres.

### Hva du må følge med på

* **Data blir eldre.** Lua leser Wikidata på nytt hver gang siden bygges, så en kandidat som ikke lenger passer, kan forsvinne før neste botkjøring. Nye kandidater kommer derimot først med ved neste botoppdatering.
* **Logg.** Før logg over revisjon, siste vellykkede kjøring, manglende sider og uventede endringer. Følg opp uteblitte botkjøringer separat.
* **Utløpsdato.** Med `gyldig_til=ÅÅÅÅ-MM-DD` vises et varsel etter den datoen. Eksempelspørringene setter ingen utløpsdato.
* **Store uttrekk.** Del spørringen i deler som ikke overlapper, og bruk `data=Mal:Del A,Mal:Del B`. Oppgi fulle sidetitler og fast gruppe i hver spørring. Delingen reduserer ikke antallet elementer som lastes når alle delene vises samtidig, så begrens også selve visningen hvis parsergrensene nærmer seg. Bygningslisten kan gjøre inntil 50 ekstra klasseoppslag per tabell for å kontrollere underklasser – se etter varsler om ufullstendig resultat.

### Datosider å prøve

Prøv 8.–10. april 1940, 19. februar 1983 og 14. oktober 2021. Kontroller:

* hvem som overtok et verv, og at begge bidragene har kilder
* publiseringsland og manuell erstatning
* datoer uten treff og en opplysning som er fjernet på Wikidata

Sammenlign ny og gammel visning etter neste botkjøring. Spørsmål om lenking og relevans drøftes separat på [Torget](https://no.wikipedia.org/wiki/Wikipedia:Torget#Datosider).

## 3. Flytt en eksisterende infoboks kontrollert

### Hva kartleggingen viser

En [skrivebeskyttet gjennomgang](../reports/parameter-audit.json) av 60 [artikler](../tools/pilot.txt) fant at 48 sider bruker minst ett utfylt parameternavn som ikke finnes i foreslått TemplateData. Alle de 30 kommuneartiklene bruker `altkart`, som dagens kommuneskjema ignorerer, og flere biografier bruker nummererte verv.

Utvalget er målrettet, ikke tilfeldig. Gjennomgangen ser bare på første infoboks på øverste nivå og velger skjema etter malnavnet. Den sier ingenting om visuell likhet eller om et felt faktisk mangler i den ferdige siden.

Slik gjentar du kartleggingen:

```sh
python -m pip install "mwparserfromhell>=0.6.6"
python tools/audit_templates.py --out reports/live-parameters.json
```

Skriptet leser offentlig wikitekst og lagrer parameternavn, antall og endringstid. Kontroller feil og manglende treff, og gå gjennom aliaser, plassholdere, kategorier, kart og kilder manuelt.

### Fremgangsmåte

1. **Forbered tilbakeføring.** Avtal hvem som er ansvarlig malvedlikeholder, og lagre revisjons-ID for alle berørte sider. Lag en separat, fungerende kopi av den gamle malen med alle avhengigheter. Sjekk at kopien ikke kaller prøvemalen.
2. **Sett opp prøvemalen.** Ta utgangspunkt i [prøvemalen](../wiki/Mal/Infoboks_prove.wikitext). La `gammel` peke til kopien, og behold `aktiv=nei` til den lokale sammenligningen er gjort. Før bare opp kontrollerte parameternavn i `tillatt`.
3. **Forstå bryteren.** Med `aktiv=ja` brukes det nye skjemaet når alle utfylte parametre både står i `tillatt` og finnes i skjemaets TemplateData (kall uten utfylte parametre bruker alltid det nye). Ukjente felt, kollisjon mellom aliaser og ugyldige skjemaer sender kallet til den gamle malen før ny visning starter. Prøv med `altkart`, `verv6`, lokale referanser og tomme verdier. Feil som oppstår *etter* at rendringen har startet, fanges ikke.
4. **Sammenlign alle 60 artiklene** i et testmiljø. Loggfør tapte verdier, endret rekkefølge, kilder, kategorier, kart, Lua-tid og antall lastede elementer. Ingen tap av manuelle opplysninger eller godkjente kilder skal stå uforklart.
   * Ved feil i malen: sett `aktiv=nei` for å få tilbake den gamle visningen.
   * Ved feil i delte moduler: gjenopprett også de lagrede modulrevisjonene, i omvendt rekkefølge av endringene.
5. **Test med redaktører.** La fem redaktører lage en variant, overstyre et felt og rette en dato uten Lua. Et foreslått mål er at fire av fem klarer oppgavene uten hjelp. Noter hvor de stopper, forbedre veiledningen og prøv igjen.
6. **Publiser forsiktig – hvis det er enighet.** Begynn med én mal og et lite utvalg sider. Kontroller etter første døgn, etter neste botkjøring og deretter ukentlig i 30 dager. Stans ved tapte lokale verdier, feil i referanser eller tidspunkter, uventede botresultater eller parserfeil. En eventuell ny standard velges først etter dokumentert sammenligning, tilbakemeldinger og lokal enighet.
