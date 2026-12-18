# Kan vi prøve en felles måte å hente opplysninger fra Wikidata på?

> Utkast til innlegg på Torget. Sett inn lenker til eksempelsider som andre kan prøve, før innlegget legges ut.

Hvor mange innbyggere har Oslo? Hvis både infoboksen og innledningen henter tallet fra Wikidata, bør de velge samme tall og samme år. Det er også fint om leseren kan slå opp kilden én gang i referanselisten.

Jeg foreslår at vi prøver ut noen maler som deler reglene for å hente slike opplysninger. Jeg vil gjerne høre hvilke eksempler vi bør prøve, og hva som må være på plass før vi eventuelt endrer en mal som allerede er i bruk.

## Hva vil dette bety for den som skriver en artikkel?

I prøvemalene kan du fortsatt fylle ut et felt selv. Skriver du inn en fødselsdato med kilde, bruker infoboksen det du har skrevet. Fjerner du datoen, kan malen hente den fra Wikidata igjen.

| Hva vil du gjøre? | Hva skriver du i infoboksen? |
| --- | --- |
| Skjule fødselsdatoen | `født=uten` |
| Skjule automatiske fotnoter ved fødsel og død | `uten_ref=født, død` |
| Skjule alle automatiske fotnoter | `referanser=nei` |
| Kreve kilde til opplysningene fra Wikidata | `kun_kildebelagt=ja` |
| Fylle ut hele boksen selv | `wikidata=nei` |
| Slå av automatisk kategorisering | `kategorier=nei` |
| Ta med felt for flere roller | `blokker=politiker, forfatter` |

Den som lager en mal, kan velge felt og rekkefølge i vanlig wikitekst. En mal for operahus kan for eksempel bruke de samme feltene som andre bygninger, men vise «Tegnet av» ved arkitektens navn. Tilsvarende kan en resultatliste brukes i flere idretter når resultatene er registrert på samme måte.

## Hvordan skal vi behandle kildene?

I forsøket krever vi kilde til blant annet folketall og areal. For en del andre opplysninger kan malen vise verdien og ta med en fotnote hvis den finner en brukbar kilde. For bilder og lenker kan fotnoten skjules. Et krav om kilde gjelder også når fotnoten er skjult.

Malen kan utelate blant annet henvisninger tilbake til Wikipedia. Den forsøker å gjenbruke samme fotnote når flere opplysninger bygger på samme kilde. Det er fortsatt vi som må sjekke at kilden er pålitelig og faktisk sier det vi gjengir.

Hva om to kilder oppgir ulike folketall for samme dato? Dersom utsagnene også har samme rang på Wikidata, kan malen prioritere én kilde og legge artikkelen i en vedlikeholdskategori. Vi kan også vise begge tallene eller la feltet stå tomt til noen har undersøkt saken. Hvilken løsning vil dere foretrekke? Bør vi være mer tilbakeholdne i biografier om levende personer?

## Hva med datosidene?

På en datoside kan ListeriaBot lage en liste over mulige hendelser. Når siden bygges, sjekker modulen hvilke hendelser som fortsatt har riktig dato på Wikidata. En bidragsyter kan for eksempel skrive om et skipsforlis selv og beholde de andre hendelsene som gjelder samme skip.

Den samme arbeidsmåten kan brukes til en liste over verk av en forfatter. En begrensning er at nye verk først kommer med når boten oppdaterer listen. Det hadde vært nyttig å prøve dette i liten skala før vi diskuterer om flere lister bør bruke samme løsning. Hva som er relevant på en datoside, må vi uansett ta stilling til redaksjonelt.

## Forslag til utprøving

Jeg foreslår at vi begynner i en sandkasse med biografier, forfattere, personer med verv og kommuner. I en gjennomgang av 60 utvalgte artikler fant vi 48 der minst ett utfylt felt manglet i den nye malens parameterliste. Alle de 30 kommuneartiklene brukte for eksempel `altkart`. Vi må se på de ferdige artiklene for å finne ut hva som faktisk vil endre seg.

La oss sammenligne gammel og ny visning side om side. Sjekk særlig egne formuleringer, kilder, historiske stedsnavn, verv, kart og kategorier. Vi bør også prøve mobilvisning og mørk modus og måle hvor lang tid sidene tar å bygge. Den gamle malen må være tilgjengelig hvis det blir nødvendig å gå tilbake.

Jeg vil gjerne ha innspill på tre ting til.

* Hvilke artikler er særlig vanskelige å få riktig? Lenker til konkrete eksempler er til stor hjelp.
* Bør lange lister vise fem oppføringer før leseren må trykke på «og … til»? Hvilke felt trenger en annen grense?
* Skal vi beholde datoer uten lenker og dagens kategorier for fødsel og død i første omgang?

Er det noen som vil prøve å lage en mal, sjekke kildene eller være med på vedlikeholdet? Hvis det er interesse for forsøket, kan vi legge fram resultatene her før vi eventuelt foreslår å endre én av de eksisterende malene.
