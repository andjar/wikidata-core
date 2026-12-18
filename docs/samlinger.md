# Lag en tabell eller liste med én oppføring per treff

Cristiano Ronaldo spilte for Manchester United i to perioder. Hvis du vil vise hvem som spilte for klubben i desember 2021, skal bare den andre perioden være med. Lager du en oversikt over hele karrieren, vil du kanskje ha begge.

Her kan du prøve tre maler på en [testwiki med modulpakken](pilot.md). De to første kan du prøve uten ListeriaBot. Eksemplene bruker små utvalg for at det skal være lett å se hva som skjer.

## Hvem spilte for laget på en bestemt dato?

Kopier dette til en sandkasse.

```wikitext
{{Lagspillere
|qid=Q18656
|elementer=Q11571
|dato=2021-12-01
}}
{{Referanser}}
```

* `qid` er laget, her [Manchester United](https://www.wikidata.org/wiki/Q18656).
* `elementer` er spillerne vi skal undersøke, her bare [Cristiano Ronaldo](https://www.wikidata.org/wiki/Q11571). Skill flere Q-ID-er med mellomrom.
* `dato` er dagen du vil undersøke. Den dagen teller med selv om spilleren kom eller sluttet akkurat da.

Prøv å endre datoen. Slik ble resultatet med [opplysningene vi brukte i testen](https://www.wikidata.org/w/index.php?title=Q11571&oldid=2584254809).

| Dato | Spiller | Fra | Til |
| --- | --- | --- | --- |
| 2005-02-01 | Cristiano Ronaldo | 2003 | 2009 |
| 2016-08-01 | Ingen treff | | |
| 2021-12-01 | Cristiano Ronaldo | 27. august 2021 | 22. november 2022 |

For den første perioden kjenner vi bare årstallene. Vi kan derfor si at 2005 faller innenfor perioden. Velger vi en dag i 2003, vet vi ikke om spilleren hadde begynt ennå. Da utelater malen raden og varsler i forhåndsvisningen.

Draktnummeret står tomt i eksemplet. Malen ser etter draktnummeret på den aktuelle perioden i laget. Den henter heller ikke dagens klubb eller kamptall til en gammel spillerliste.

**En plass på landslaget er ikke det samme som et uttak til et mesterskap.** Denne malen undersøker lagtilhørighet (P54). Skal du dokumentere et uttak, trenger du en kilde til selve uttaket. Ikke bruk alle som var på landslaget i løpet av året som VM-tropp.

## Hvilke perioder hadde en person et verv?

```wikitext
{{Innehavere av verv
|qid=Q2334076
|elementer=Q57665
|fra=2000-01-01
|til=2014-01-01
}}
{{Referanser}}
```

Her er `qid` vervet som Norges statsminister. Vi ber malen undersøke én person, Jens Stoltenberg. Begge periodene hans overlapper med tidsrommet vi har valgt.

| Navn | Fra | Til |
| --- | --- | --- |
| Jens Stoltenberg | 17. mars 2000 | 19. oktober 2001 |
| Jens Stoltenberg | 17. oktober 2005 | 16. oktober 2013 |

Prøv å endre sluttdatoen til 1. januar 2005. Da skal bare den første raden være igjen. Vil du ha med flere statsministre, kan du legge til flere personer i `elementer` eller bruke en dataside.

## Hvordan kan jeg lage en punktliste fra samme dataside?

Lagre denne linjen på en egen side, for eksempel «Bruker:Eksempel/Verk». Bytt ut «Eksempel» med brukernavnet ditt.

```wikitext
{{Wikidataindeks/rad|gruppe=Q36661|antall=1|liste=Q669694@P50}}
```

Bruk deretter den samme siden i begge malene.

```wikitext
{{Bibliografi|qid=Q36661|data=Bruker:Eksempel/Verk}}

{{Verk i punktliste|qid=Q36661|data=Bruker:Eksempel/Verk}}
{{Referanser}}
```

Den første malen viser en tabell. Den andre viser et punkt med *Et dukkehjem* og utgivelsesåret 1879. Begge sjekker på Wikidata at Henrik Ibsen (Q36661) står som forfatter (P50).

## Lag din egen mal

I [malen for verv](../wiki/Mal/Innehavere_av_verv.wikitext) er det denne oppskriften som gjør jobben.

```wikitext
{{#invoke:WikidataOppskrift|tabell
|grunnlag=samling
|relasjon=P39
|tidsregel=overlapper
|sorter=fra
|kolonne1=navn
|kolonne2=fra
|kolonne3=til
|kolonne4=kilder
}}
```

Du velger egenskap, tidsregel og kolonner **i malen**. Med `|beskrivelse=Viser hvem som hadde vervet i det valgte tidsrommet.` gir du en kort forklaring både på malsiden og i det visuelle redigeringsverktøyet. Bidragsyteren velger elementene og datoene **i artikkelen**. Prøv å bytte ut `P39` med `P54`. Nå kan du bruke samme oppskrift for å finne alle periodene en spiller var i en klubb.

### Hva skal telle som én rad?

Med `rad=utsagn` får du én rad for hver periode som passer. Dette er standard. Med `rad=element` ber du om én rad per element. Hvis to utsagn fortsatt passer etter at tidsrom og kildekrav er sjekket, utelater malen elementet og varsler i forhåndsvisningen. Bruk `rad=utsagn` for å se de ulike treffene.

### Rett et enkelt treff

Bruk `utelat=Q57665` hvis du vil fjerne alle periodene til én person. Vil du beholde den ene perioden, kan du i stedet skrive `utelat_hendelse=` og lime inn ID-en til utsagnet du vil skjule. En slik ID begynner med elementets Q-ID etterfulgt av et dollartegn. Du finner den i feltet `id` på utsagnet i [Wikidatas JSON-visning](https://www.wikidata.org/wiki/Special:EntityData/Q57665.json). Med `utelat_hendelse=Q57665@P39` skjuler du alle vervene til personen i denne listen.

Skill flere unntak med mellomrom. De gjelder både håndskrevne lister og datasider. Malen tar hensyn til unntakene før den sjekker om flere perioder passer. Dette gjelder oppskrifter med `grunnlag=samling`.

### Velg tidspunkt eller tidsrom

| Tidsregel i malen | Fyll ut i artikkelen | Hva kommer med? |
| --- | --- | --- |
| `på_dato` | `dato` | Perioden omfatter dagen du valgte. |
| `overlapper` | `fra` og `til` | Minst én dag er felles. |
| `i_periode` | `fra` og `til` | Perioden dekker hele tidsrommet du valgte. |
| `hendelse_på` | `dato` | Tidspunktet er den dagen. |
| `før` eller `etter` | `dato` | Tidspunktet er strengt før eller etter den dagen. |
| `siste_før` | `dato` | Siste kjente tidspunkt til og med den dagen, for hvert element. |

De tre første reglene bruker startdato (P580) og sluttdato (P582). De øvrige bruker tidspunkt (P585). Malen leser datoene fra kvalifikatorene på det enkelte utsagnet. Bruk datoer på formen ÅÅÅÅ-MM-DD. Uten tidsregel får du alle perioder, og malen gir beskjed hvis du likevel oppgir datoer.

Denne prøveversjonen er forsiktig. Den utelater perioder som mangler start eller slutt, også når et medlemskap kan være pågående. Den bruker gregorianske datoer fra år 1 til 9999. Usikre datoer, flere startdatoer på samme utsagn og andre kalendere kan føre til at en rad utelates. Med `siste_før` må tidspunktet kunne avgjøres på dagen. Hvis en annen opplysning for samme element ikke kan tidfestes, kan hele elementet bli utelatt. Sjekk varslene i forhåndsvisningen.

Tenk deg at en person tiltrådte 15. august og gikk av i august samme år. Hvis opplysningene stemmer, kan personen tidligst ha gått av den 15. Med `på_dato` får du derfor treff den dagen. For 16. august er svaret usikkert. Har Wikidata derimot en sluttdato før første mulige start, får du varsel om at perioden ikke kunne avgjøres.

### Velg kolonner

`navn` viser elementet som undersøkes. `relasjon` viser elementet det peker på, for eksempel vervet. Du kan også bruke `fra`, `til`, `tidspunkt`, `født` og `kilder`. Uten tidsregel kan du bruke flere av [feltene i oppskriftene](oppskrifter.md). En kolonne med en verdi som kan ha endret seg siden den valgte datoen, bør hente verdien fra selve perioden.

Slik henter [lagmalen](../wiki/Mal/Lagspillere.wikitext) draktnummeret fra en kvalifikator på spillerens tilknytning til laget.

```wikitext
|kolonne2=nummer
|kvalifikator2=P1618
|format2=tekst
|etikett2=Draktnummer
```

Gi kolonnen et eget kort navn. Nummeret etter hver innstilling viser hvilken kolonne den gjelder. Bruk `kun_kildebelagt=ja` i artikkelen for å kreve en brukbar kilde på utsagnet. Sjekk selv om kilden også dokumenterer datoene og draktnummeret.

### Bruk en egen mal for hvert treff

Bytt ut `tabell` med `forHver` i oppskriften for verv for å lage en punktliste. Legg til `|mal=Verv i liste` i oppskriften hvis du vil bestemme ordlyden. Opprett «Mal:Verv i liste» med følgende innhold.

```wikitext
* {{{navn}}} hadde vervet fra {{{fra}}} til {{{til}}}.{{{kilder|}}}
```

Modulen kaller malen én gang per rad med ferdig formaterte verdier. Du kan bruke kolonnenavnene og `{{{qid}}}`, som er ID-en til personen på raden. La `kilder` være med i radmalen hvis du ber om kilder i oppskriften. Velg radmalen i oppskriften, så kan ikke et malkall i en artikkel endre hvilken mal som kjøres.

## La ListeriaBot finne spillerne

Nedenfor bruker vi det opprinnelige formatet. For en ny prøveside kan du bruke [Wikidataindeks v1](indeksformat.md). Det nye søket tar hensyn til datopresisjon, og raden oppgir både egenskap og tidsregel. En liste for én bestemt dag kan dermed ikke forveksles med en oversikt over hele sesongen.

Begynn gjerne med en håndskrevet rad i sandkassen. Denne raden sier at vi skal undersøke Ronaldos tilknytning til Manchester United 1. desember 2021.

```wikitext
{{Wikidataindeks/rad|gruppe=Q18656|dato=2021-12-01|antall=1|liste=Q11571@P54}}
```

Når du har avtalt kjøring med den som driver boten, kan du legge [spørringen for lagspillere](../wiki/Mal/Wikidataindeks_P54.wikitext) på «Mal:Wikidataindeks/P54/Q18656/2021-12-01». Bruk hele tittelen på datasiden i artikkelen.

```wikitext
{{Lagspillere
|qid=Q18656
|dato=2021-12-01
|data=Mal:Wikidataindeks/P54/Q18656/2021-12-01
}}
```

Spørringen finner mulige spillere ut fra årstallet. Den krever både start og slutt på perioden. Spillere som fortsatt er på laget, kan derfor mangle i listen. Den bruker `p:P54` og `ps:P54` for også å få med tidligere perioder med normal rang. Lua sjekker så datoene for hvert enkelt utsagn. To perioder for samme spiller teller som ett element i `antall`, selv når det blir to rader i tabellen.

* Sjekk at boten leser lagets Q-ID og datoen fra sidetittelen, og at en tom liste gir `antall=0` selv om boten utelater `liste`. Prøv først på en testwiki.
* `dato` på raden er dagen listen gjelder. Bruk en egen dataside for en annen dag. `gyldig_til` angir når det skal varsles om en gammel liste. Ingen av disse datoene sier når boten sist kjørte.
* For en oversikt over flere perioder trenger du en liste uten datoavgrensning. En datert indeks kan utelate personer som var med på andre tidspunkt.
* Med `grunnlag=samling` kan du kombinere `data` og `elementer` for å legge til kandidater mellom to oppdateringer. Bruk `utelat=Q…` for å fjerne noen fra begge listene. Alle må fortsatt ha et utsagn som viser til riktig lag eller verv.
* Uten `elementer` og `data` leter modulen etter en udatert liste på `Mal:Wikidataindeks/<egenskap>/<Q-ID>`. Du kan også oppgi flere sidetitler med komma mellom.

Se [prøveplanen](pilot.md) før du tar i bruk automatiske oppdateringer.
