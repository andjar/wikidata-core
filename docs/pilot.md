# Prøvedrift og tilbakeføring

**Status for 0.2.0a1** · Koden og prøvedataene finnes i Git. Forsøk på en installert wiki, avtale med botoperatør, redaktørtest og godkjenning på Wikipedia gjenstår. Ingen av målnavnene er reservert.

## Installer først på en isolert wiki

1. Kjør kontrollene i README og `python tools/bundle.py --out reports/pilot.zip`. Pakk ut og les `manifest.json`. Det viser sidetittel, fil, innholdsmodell og SHA-256. Sidetallene er filnavn. Bruk rekkefølgen nedenfor ved installasjon. Bytt ut plassholderne `<QID>` og `<YYYY-MM-DD>` med faktiske verdier.
2. Kontroller at Scribunto, Wikibase Client, Cite, TemplateStyles og TemplateData finnes. Kart krever Kartographer. Kontroller lokale maler for Referanser, Dokumentasjon, flagg, medaljer og rødliste. Datasideforsøk med bot krever Wikidata list, Wikidata list end og avtalt kjøring av ListeriaBot. Bruk håndskrevne prøverader inntil dette er på plass.
3. Legg inn JSON med innholdsmodell JSON og stilarket med sanitized-css. Legg deretter inn alle modulene med innholdsmodell Scribunto. Start med WikidataKjerne og undermodulene. Ta så Infoboks, Tabell, Datoside, medaljer og inngangsmoduler. Bruk de nøyaktige navnene i manifestet, også for filer med ø og understrek. Installer alle avhengighetene før du tester.
4. Legg inn radmaler og eventuelle datasider, deretter vanlige maler, dokumentasjon og hjelpesiden. Kontroller TemplateData med VisualEditor. Bevar kildehistorikk og kreditering ved kopiering, se ATTRIBUTION.md. Avklar lisenser og lokale regler før videre distribusjon.
5. Prøv [oppskriftene](oppskrifter.md). Kontroller kildelenker, redigeringslenker, sortering, leserekkefølge, smal skjerm, mørk modus og utskrift. Sammenlign med fasiten og åpne kildene. Mål faktiske parsergrenser i forhåndsvisning. Det avgrensede InfoboksV2-uttrekket deler fortsatt kjernenavn med ordinære moduler.

## Prøv kompakte indekser

Bruk dette formatet som kandidat til en senere standard. Behold de eksisterende formatene for Datoside og Ordførerliste under forsøket.

| Bruksområde | Mal for datasiden | Eksempel på målside |
|---|---|---|
| Forfatterverk | [P50](../wiki/Mal/Wikidataindeks_P50.wikitext) | `Mal:Wikidataindeks/P50/Q36661` |
| Bygninger | [P131](../wiki/Mal/Wikidataindeks_P131.wikitext) | `Mal:Wikidataindeks/P131/Q5245991` |
| Utgaver | [P629](../wiki/Mal/Wikidataindeks_P629.wikitext) | `Mal:Wikidataindeks/P629/Q669694` |
| Dato | [Dataside](../wiki/Mal/Datoside_data.wikitext) og [spørring](../wiki/Mal/Datoside_sporring.wikitext) | `Mal:Datoside/data/1940-04-10` |

* Kjør først spørringen med utfylte variabler i Query Service. Kontroller at boten utvider `SUBPAGENAME`, `SERVERNAME` og maler riktig på testwikien. Bruk eksplisitt element, dato og nettsted ved behov. Kontroller at resultatet skrives som flate, navngitte parametre med avtalte radmaler. Frekvensen i eksemplene er sju dager. Faktisk kjøretid må bekreftes med botoperatøren.
* Kontroller gruppen og antall **ulike elementer per rad** etter to vellykkede kjøringer. Et element kan ha flere stier. Sammenlign også unike nøkler og viste hendelser. En tom liste krever `antall=0`. Manglende side eller manglende rader gir en feil. En feil må undersøkes før publisering.
* En gammel kandidat kan forsvinne fra visningen når Wikidata leses på nytt. Nye kandidater kommer først inn ved neste oppdatering. Før logg over revisjon, siste vellykkede kjøring, manglende sider og uventede endringer. Valgfri `gyldig_til=ÅÅÅÅ-MM-DD` gir et varsel etter datoen. Eksempelspørringene setter ikke utløpsdato. Følg opp uteblitte botkjøringer separat.
* Ved store uttrekk, del spørringen i disjunkte deler og bruk `data=Mal:Del A,Mal:Del B`. Oppgi fulle sidetitler og fast gruppe i hver spørring. Deling av datalagringen reduserer ikke antallet elementer som lastes når alle delene vises samtidig. Begrens også selve visningen hvis parsergrensene nærmer seg. Bygningslisten kan gjøre inntil 50 ekstra klasseoppslag per tabell for å kontrollere underklasser. Kontroller varsler om ufullstendig resultat.
* Prøv 8.–10. april 1940, 19. februar 1983 og 14. oktober 2021. Kontroller hvem som overtok et verv, kilder for begge bidrag, publiseringsland, manuell erstatning, datoer uten treff og en fjernet opplysning. Sammenlign ny og gammel visning etter neste botkjøring. Drøft lenking og relevans separat på [Torget](https://no.wikipedia.org/wiki/Wikipedia:Torget#Datosider).

## Flytt en eksisterende infoboks kontrollert

Den [skrivebeskyttede gjennomgangen](../reports/parameter-audit.json) av 60 [artikler](../tools/pilot.txt) fant minst ett utfylt parameternavn uten treff i foreslått TemplateData på 48 sider. Alle 30 kommuneartiklene brukte `altkart`, som dagens kommuneskjema ignorerer. Flere biografier benyttet nummererte verv. Utvalget er målrettet. Sammenligningen tar første infoboks på øverste nivå og foreslår skjema etter malnavn. Den sier ingenting om visuell likhet eller om et felt faktisk mangler i gjengivelsen.

For å gjenta kartleggingen, installer `python -m pip install "mwparserfromhell>=0.6.6"` og kjør `python tools/audit_templates.py --out reports/live-parameters.json`. Den leser offentlig wikitekst og lagrer navn, antall og endringstid. Kontroller feil og manglende treff. Gjennomgå også aliaser, plassholdere, kategorier, kart og kilder manuelt.

1. Avtal ansvarlig malvedlikeholder og lagre revisjons-ID for alle berørte sider. Lag en separat fungerende kopi av gammel mal med nødvendige avhengigheter. Sjekk at kopien ikke kaller prøvemalen.
2. Ta utgangspunkt i [prøvemalen](../wiki/Mal/Infoboks_prove.wikitext). `gammel` skal vise til kopien. Behold `aktiv=nei` til lokal sammenligning er gjennomført. Sett bare kontrollerte parameternavn i `tillatt`.
3. Med `aktiv=ja` bruker kall uten utfylte parametre det nye skjemaet. Alle utfylte parametre må både være tillatt og finnes i skjemaets TemplateData. Ukjente felt, kollisjon mellom aliaser og ugyldige skjemaer gir gammel mal før ny visning starter. Prøv med `altkart`, `verv6`, lokale referanser og tomme verdier. Koden fanger ikke feil som oppstår etter at rendringen har startet.
4. Sammenlign gammel og ny side for alle 60 artiklene i et testmiljø. Loggfør tapte verdier, endret rekkefølge, kilder, kategorier, kart, Lua-tid og antall elementer. Ingen tap av manuelle opplysninger eller godkjente kilder kan stå uforklart. Ved feil skal `aktiv=nei` bringe tilbake den gamle visningen. Ved feil i delte moduler, gjenopprett også de lagrede modulrevisjonene i omvendt endringsrekkefølge.
5. La fem redaktører prøve å lage en variant, overstyre et felt og rette en dato uten Lua. Foreslått mål er at fire klarer oppgavene uten hjelp. Registrer hvor de stopper. Revider veiledningen og prøv igjen.
6. Avtal eventuell publisering lokalt. Begynn med én mal og et lite utvalg. Kontroller etter første døgn, etter neste botkjøring og ukentlig i 30 dager. Stans ved tapte lokale verdier, feil referanser, feil tidspunkt, uventede botresultater eller parserfeil. Velg eventuell ny standard først etter dokumentert sammenligning, tilbakemelding og lokal enighet.
