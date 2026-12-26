# Lag en tabell eller liste med én oppføring per treff

Cristiano Ronaldo spilte for Manchester United i to perioder. Hvis du vil vise hvem som spilte for klubben i desember 2021, skal bare den andre perioden være med. Lager du en oversikt over hele karrieren, vil du kanskje ha begge.

Her kan du prøve tre maler på en [testwiki med modulpakken](pilot.md). Ingen av eksemplene krever at boten kjører. Eksemplene bruker små utvalg for at det skal være lett å se hva som skjer.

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

Utelater du `fra` og `til`, viser malen alle periodene. Det krever en dataside uten datoer, for eksempel én felles side for alle ordførerverv. Se [Én side for mange verv](indeksformat.md#én-side-for-mange-verv).

## Hvordan kan jeg lage en punktliste fra samme dataside?

Her kan du prøve med en kopi av en rad fra boten. ListeriaBot fyller ut `antall` automatisk når den oppdaterer listen. Lagre hele raden på en egen side, for eksempel «Bruker:Eksempel/Verk». Bytt ut «Eksempel» med brukernavnet ditt.

```wikitext
{{Wikidataindeks/v1|type=relasjon|gruppe=Q36661|egenskap=P50|antall=1|liste=Q669694@P50}}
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

Skill flere unntak med mellomrom. De gjelder både håndskrevne lister og datasider. Malen tar hensyn til unntakene før den sjekker om flere perioder passer. Du kan også gjøre slike unntak i bibliografier og lister over utgaver og bygninger.

### Velg tidspunkt eller tidsrom

| Tidsregel i malen | Fyll ut i artikkelen | Hva kommer med? |
| --- | --- | --- |
| `på_dato` | `dato` | Perioden omfatter dagen du valgte. |
| `overlapper` | `fra` og `til` | Minst én dag er felles. |
| `i_periode` | `fra` og `til` | Perioden dekker hele tidsrommet du valgte. |
| `hendelse_på` | `dato` | Tidspunktet er den dagen. |
| `før` eller `etter` | `dato` | Tidspunktet er strengt før eller etter den dagen. |
| `siste_før` | `dato` | Siste kjente tidspunkt til og med den dagen, for hvert element. Passer for målinger som folketall. |

De tre første reglene bruker startdato (P580) og sluttdato (P582). De øvrige bruker tidspunkt (P585). Malen leser datoene fra kvalifikatorene på det enkelte utsagnet. Bruk datoer på formen ÅÅÅÅ-MM-DD. Uten tidsregel får du alle perioder, og malen gir beskjed hvis du likevel oppgir datoer.

Denne prøveversjonen er forsiktig. Den utelater perioder som mangler start eller slutt, også når et medlemskap kan være pågående. Se [Pågående perioder](#pågående-perioder) for hvordan du tar med perioder der sluttdatoen er oppgitt som «ingen verdi». Den bruker gregorianske datoer fra år 1 til 9999. Usikre datoer, flere startdatoer på samme utsagn og andre kalendere kan føre til at en rad utelates. Med `siste_før` kan et tidspunkt oppgitt med bare år eller måned brukes så lenge det er klart hvilken måling som er nyest. En måling fra «1801» stenger altså ikke for en måling fra 1. juni 2017. Hvis to målinger kan være fra samme tid, for eksempel «2017» og 1. juni 2017, eller en måling mangler tidspunkt, får du ingen rad for elementet. Sjekk varslene i forhåndsvisningen.

Tenk deg at en person tiltrådte 15. august og gikk av i august samme år. Hvis opplysningene stemmer, kan personen tidligst ha gått av den 15. Med `på_dato` får du derfor treff den dagen. For 16. august er svaret usikkert. Har Wikidata derimot en sluttdato før første mulige start, får du varsel om at perioden ikke kunne avgjøres.

### Valgfritt tidsrom

Som standard må artikkelen oppgi dato eller tidsrom når oppskriften har en tidsregel. Med `|valgfri_tid=ja` kan bidragsyteren la datoene stå tomme for å vise alle periodene. Malen bruker da bare datasider uten datoer. `Mal:Innehavere av verv` har dette slått på. I en tabelldefinisjon heter innstillingen `rader.tidValgfri = true`.

### Pågående perioder

På Wikidata kan sluttdatoen (P582) stå som «ingen verdi». Det betyr at perioden ikke er over – spilleren er fortsatt på laget, eller personen har fortsatt vervet. Som standard regnes også dette som usikkert. Legg til `|åpen_slutt=ja` i oppskriften for å regne slike perioder som pågående.

```wikitext
{{#invoke:WikidataOppskrift|tabell
|grunnlag=samling
|relasjon=P54
|tidsregel=på_dato
|åpen_slutt=ja
|kolonne1=navn
|kolonne2=fra
|kolonne3=kilder
}}
```

* Innstillingen hører til malen, ikke artikkelen. Den virker bare sammen med `på_dato`, `overlapper` og `i_periode`.
* Bare «ingen verdi» teller. En sluttdato som mangler helt, kan like gjerne være glemt, og den regnes fortsatt som usikker. Det samme gjelder «ukjent verdi».
* En pågående periode er bekreftet fram til i dag. Spør du om en dato fram i tid, får du ingen treff og et varsel.
* Kontroller at datasiden også tar med pågående perioder. Eksempelspørringene for lag og verv krever en sluttdato. Se [indeksformatet](indeksformat.md#hva-kan-falle-utenfor-søket) for en variant som tar med «ingen verdi».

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

Prøv først å lagre denne eksempelraden fra boten på «Bruker:Eksempel/Lag». Bytt ut «Eksempel» med brukernavnet ditt.

```wikitext
{{Wikidataindeks/v1|type=relasjon|gruppe=Q18656|egenskap=P54|tidsregel=på_dato|dato=2021-12-01|antall=1|liste=Q11571@P54}}
```

Bytt ut `elementer=Q11571` i det første eksemplet med `data=Bruker:Eksempel/Lag`. Sjekk at du får samme spiller, periode og kilder.

Når boten kan kjøre, følger du [oppskriften for lag](indeksformat.md#sett-opp-en-side-for-listeriabot). Etter første oppdatering kan du prøve `{{Lagspillere|qid=Q18656|dato=2021-12-01}}`. Malen finner listen på `Mal:Wikidataindeks/v1/P54/Q18656` (eller en felles klasseside). Samme side kan brukes for ulike datoer fordi Lua filtrerer periodene mot Wikidata.
