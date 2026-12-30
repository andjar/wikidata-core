# Vedlikehold av maler og moduler

Skal du lage en mal med felt som allerede finnes? Begynn med [oppskriftene](oppskrifter.md). Her ser vi på hva du kan gjøre når du må endre et felt, en regel eller selve modulen.

## Hvor skal jeg gjøre endringen?

| Jeg vil … | Begynn her |
| --- | --- |
| endre en melding, en kategori eller måten datoer lenkes på | [i18n.json](../wiki/Modul/WikidataKjerne/data/i18n.json) |
| endre hvilke kilder som prioriteres | [kildescore.json](../wiki/Modul/WikidataKjerne/data/kildescore.json) |
| legge til et felt som flere maler kan bruke | [egenskaper.lua](../wiki/Modul/WikidataKjerne/egenskaper.lua) |
| endre radene i én infoboks | Skjemaet for [biografier](../wiki/Modul/Infoboks/biografi.lua), [kommuner](../wiki/Modul/Infoboks/norsk_kommune.lua) eller en annen mal i samme mappe |
| endre en rad som flere infobokser bruker | [person.lua](../wiki/Modul/Infoboks/felles/person.lua), [sted.lua](../wiki/Modul/Infoboks/felles/sted.lua) og [filtre.lua](../wiki/Modul/Infoboks/felles/filtre.lua) |
| endre rekkefølgen på kolonnene i en tabell | Tabelldefinisjonen, for eksempel [verv.lua](../wiki/Modul/Tabell/verv.lua) |
| finne ut hvorfor et utsagn ble valgt | [utvalg.lua](../wiki/Modul/WikidataKjerne/utvalg.lua) og [kilde.lua](../wiki/Modul/WikidataKjerne/kilde.lua) |
| endre hvordan en fotnote ser ut | [sitat.lua](../wiki/Modul/WikidataKjerne/sitat.lua) |
| endre hvordan datoer i en liste sammenlignes med en dato eller et tidsrom | [tidsutvalg.lua](../wiki/Modul/WikidataKjerne/tidsutvalg.lua) |
| endre seksjoner, ordlyd eller klasser på datosidene | [Datoside/typer.lua](../wiki/Modul/Datoside/typer.lua) |
| endre kalenderskille, helligdager eller primstav på datosidene | [sprak.json](../wiki/Modul/WikidataKjerne/data/sprak.json), [Datoside/kalender.lua](../wiki/Modul/Datoside/kalender.lua) og [kalender.json](../wiki/Modul/Datoside/kalender.json) |
| endre utseende og mørk modus for tabeller, medaljer og etterfølgerbokser | [Tabell/styles.css](../wiki/Modul/Tabell/styles.css) |
| lage eller tilpasse en generell embetsliste | [Tabell/embete.lua](../wiki/Modul/Tabell/embete.lua) og [Tabell/format/embete.lua](../wiki/Modul/Tabell/format/embete.lua) |
| endre etterfølgerboks eller grupperte eksterne lenker | [Etterfolgerboks.lua](../wiki/Modul/Etterfolgerboks.lua) og [Wikidatalenker/data.json](../wiki/Modul/Wikidatalenker/data.json) |
| prøve en ny versjon av en mal eller gå tilbake til den gamle | [Prøvedrift og tilbakeføring](pilot.md) og [sync_nowiki.py](../tools/sync_nowiki.py) |
| tilpasse modulene til en annen språkutgave | [Den engelske veiledningen](architecture.md) og [sprak.json](../wiki/Modul/WikidataKjerne/data/sprak.json) |

## Slik henger delene sammen

Alle visningene – infobokser, tekstmaler, tabeller, punktlister, etterfølgerbokser, eksterne lenker og datosider – går gjennom de samme tre trinnene. Det er derfor samme utsagn og samme kilde som havner i artikkelen, uansett hvilken mal som viser opplysningen.

| Trinn | Spørsmål | Moduler |
| --- | --- | --- |
| A · Finn kandidater | Hvilke elementer skal vi undersøke? | [definisjon.lua](../wiki/Modul/WikidataKjerne/definisjon.lua) (sidens element eller `qid`), [samling.lua](../wiki/Modul/WikidataKjerne/samling.lua) (`elementer` og datasider), [dataside.lua](../wiki/Modul/WikidataKjerne/dataside.lua) og [indeks.lua](../wiki/Modul/WikidataKjerne/indeks.lua) (lesing og kontroll av Wikidataindeks v1) |
| B · Velg utsagn | Hvilke utsagn på hver kandidat passer? | [utvalg.lua](../wiki/Modul/WikidataKjerne/utvalg.lua) (rang, vilkår, kilder, konflikter), [tidsutvalg.lua](../wiki/Modul/WikidataKjerne/tidsutvalg.lua) (dato og tidsrom), [kilde.lua](../wiki/Modul/WikidataKjerne/kilde.lua) (brukbare kilder) |
| C · Vis | Hvordan skal treffene se ut? | [Infoboks/motor.lua](../wiki/Modul/Infoboks/motor.lua), [Wikidatatekst.lua](../wiki/Modul/Wikidatatekst.lua), [Tabell/motor.lua](../wiki/Modul/Tabell/motor.lua), [Etterfolgerboks.lua](../wiki/Modul/Etterfolgerboks.lua), [Wikidatalenker.lua](../wiki/Modul/Wikidatalenker.lua), [radliste.lua](../wiki/Modul/WikidataKjerne/radliste.lua) og [Datoside.lua](../wiki/Modul/Datoside.lua), med [formater.lua](../wiki/Modul/WikidataKjerne/formater.lua) og [sitat.lua](../wiki/Modul/WikidataKjerne/sitat.lua) |

Hvert treff fra trinn B tar med seg det opprinnelige utsagnet, elementet og egenskapen. Fotnoten lages først i trinn C, når visningen vet hvilke treff som faktisk kommer med. Et utsagn som faller bort, gir derfor aldri en fotnote. Under alt ligger [oppslag.lua](../wiki/Modul/WikidataKjerne/oppslag.lua), som henter bare de delene av et element vi trenger, og husker svaret resten av siden.

Ingen av modulene kjører SPARQL. Spørringene står på datasidene og kjøres av ListeriaBot, utenfor artikkelen. Lua kontrollerer bare det boten har skrevet, mot Wikidata slik det er når siden bygges.

## Følg et folketall fra Wikidata til artikkelen

Hvorfor viser infoboksen bare ett folketall når Wikidata har mange? Prøv dette i forhåndsvisningen.

```wikitext
{{#invoke:WikidataKjerne|forklar|felt=befolkning|qid=Q585}}
```

Q585 er Oslo. Hvert *utsagn* om folketall (P1082) kan ha et tidspunkt (P585) og opplysninger om hvilken del av kommunen tallet gjelder (P518). Slike tilleggsopplysninger kalles *kvalifikatorer*. Kildene hører til det enkelte utsagnet.

1. Feltet `befolkning` i [feltlisten](../wiki/Modul/WikidataKjerne/egenskaper.lua) utelater tall som gjelder en del av området. Mangler det et tall for hele kommunen, blir feltet tomt.
2. [Kommuneinfoboksen](../wiki/Modul/Infoboks/felles/sted.lua) og [Wikidatatekst](../wiki/Modul/Wikidatatekst.lua) (`befolkning` / `kilde`, som `{{Befolkning}}` og `{{Wikidata-kilde}}` kaller; [Befolkning.lua](../wiki/Modul/Befolkning.lua) videresender hit) bruker `hentBefolkning` for å velge ett tall med kilde. Funksjonen tar hensyn til både rang og tidspunkt.
3. [Befolkningstabellen](../wiki/Modul/Tabell/befolkning.lua) bruker den samme regelen om delområder. Den viser utviklingen over tid og kan derfor ha mange rader.

`forklar` viser utvalget fra Wikidata. Hvis artikkelen viser noe annet, se også etter en verdi i selve malkallet. Prøv å bytte ut `felt=befolkning` med `egenskap=P1082`. Da ser du hva som skjer uten særreglene for folketall.

## Endre felles innstillinger

### Datoer og kategorier

I [i18n.json](../wiki/Modul/WikidataKjerne/data/i18n.json) velger du hvordan infoboksene skal lenke datoer. Endre `lenking` under `dato`. Datoer i fotnoter, som besøksdato og arkivdato, får ingen lenke.

| Verdi | Når det finnes en artikkel om datoen | Når det ikke finnes en artikkel om datoen |
| --- | --- | --- |
| `ingen` (standard) | `22. juli 2011` | `12. desember 1863` |
| `spesifikk_hvis_finnes` | `[[22. juli 2011]]` | `12. desember 1863` |
| `spesifikk` | `[[22. juli 2011]]` | `[[12. desember 1863]]` |
| `dag_og_aar` | `[[22. juli]] [[2011]]` | `[[12. desember]] [[1863]]` |

Under `kategorier` står kategorinavnene uten «Kategori:». Du kan for eksempel endre navnet på vedlikeholdskategorien `motstridendeWikidata` eller skrive `""` for å utelate den. Avklar endringer i kategorinavn med dem som følger opp artiklene.

Under `automatiskeKategorier` velger du hvilke regler som skal gjelde. I prøveversjonen er `foedslerOgDoedsfall` slått på. Reglene for lærested (`almaMater`), parti, embete og takson er slått av. Når en regel er slått av, hopper modulen over oppslagene for denne regelen.

`vedlikehold` slår alle vedlikeholdskategoriene av eller på samlet. Det er kategorier som sier noe om hvordan malen er brukt eller om tilstanden til dataene, ikke om emnet:

* ukjente parametre, `uten`, `wikidata=nei` og lokale verdier som avviker fra eller samsvarer med Wikidata (infobokser)
* levende personer med opplysninger uten kilde (`blpUtenKilde`)
* feil på eller utdaterte datasider (`indeksFeil`, `indeksUtdatert`), både i tabeller og på datosider
* datosider med uklassifiserte elementer eller elementer uten beskrivelse
* ordførerlister med mangler, gamle folketall og rødlistestatus som står både lokalt og på Wikidata

Bryteren er slått på. Varslene i forhåndsvisningen vises uansett. Innholdskategorier som «Fødsler i 1959», «Levende personer» samt årskategorien (`[[Kategori:1940|04-10]]`) og den skjulte samlekategorien `Kategori:Datosider` (`hovedkategori` i [Datoside/typer.lua](../wiki/Modul/Datoside/typer.lua)) styres av sine egne regler og påvirkes ikke. Navnene på vedlikeholdskategoriene står under `kategorier`, også de som deles av flere moduler. Navnene på de to vedlikeholdskategoriene som bare gjelder datosider, står i `kategorier` i [Datoside/typer.lua](../wiki/Modul/Datoside/typer.lua).

### Hvilken kilde får fotnoten?

I [kildescore.json](../wiki/Modul/WikidataKjerne/data/kildescore.json) betyr lavere poengsum høyere prioritet. Poengene brukes til å velge mellom kilder. En bidragsyter må fortsatt sjekke om kilden er pålitelig og dekker opplysningen.

* `domeneScore`, `enhetScore` og `spraakScore` gir poeng etter nettsted, verk eller utgiver og språk.
* `ekskluderEgenskaper`, `ekskluderDomener` og `ekskluderEnheter` utelukker blant annet henvisninger tilbake til Wikipedia.
* `maksKilder` angir hvor mange kilder som normalt skal vises per utsagn. Noen maler setter en egen grense. `Befolkning` ber for eksempel om én kilde.
* `vanligeAutoriteter` inneholder lenkemønstre for noen vanlige eksterne ID-er. Disse går foran mønsteret på Wikidata. Sammenlign med P1630 når du endrer dem.

Vil du endre hvordan en kilde vises i fotnoten, kan du tilpasse [sitat.lua](../wiki/Modul/WikidataKjerne/sitat.lua). Reglene for hvilke kilder som blir valgt, ligger i kildemodulen.

For andre ID-er kan [kildemodulen](../wiki/Modul/WikidataKjerne/kilde.lua) slå opp lenkemønsteret og det tilhørende oppslagsverket på Wikidata. Den kan også lage en henvisning fra en nettadresse (P854) eller et verk (P248). En henvisning til et verk alene hjelper lite hvis modulen ikke finner tittelen. Da kan den velge en annen kilde.

### Hvilken verdi blir vist når kildene er uenige?

Tenk deg at to utsagn gir ulike folketall for samme dato. Slik går [utvalgsmodulen](../wiki/Modul/WikidataKjerne/utvalg.lua) fram når feltet skal vise én verdi.

1. Den utelater foreldede utsagn og sjekker vilkårene for feltet.
2. Den prøver utsagn med foretrukket rang før utsagn med normal rang. Innenfor samme rang velger den dato etter regelen for feltet. Et nyere tall med normal rang går derfor ikke automatisk foran et eldre tall med foretrukket rang.
3. Krever feltet kilde, faller utsagn uten brukbar kilde bort. Hvis ingen på dette nivået oppfyller kravet, prøver modulen neste dato eller rang blant utsagnene den har hentet.
4. Står flere verdier likt, får et utsagn med kilde forrang. Deretter teller kildens poengsum. To ulike verdier på samme nivå regnes som en konflikt. Flere kilder til samme verdi gir ingen konflikt.

Med `rang = 'beste'` henter modulen bare den høyeste rangen som finnes. Den kan da ikke gå videre til normal rang hvis alle foretrukne utsagn mangler kilde. Bruk `rang = 'alle'` når begge rangene skal vurderes.

## Lag eller endre en infoboks

Med et eget skjema kan du dele inn boksen i seksjoner og bruke ferdige rader fra andre infobokser. Legg skjemaet under «Modul:Infoboks/bygning» på en testwiki. I selve malen holder det å skrive `{{#invoke:Infoboks/motor|vis|bygning}}`.

```lua
-- Modul:Infoboks/bygning
local sted = require('Modul:Infoboks/felles/sted')

return {
	klasse = 'bygning',
	malNavn = 'Infoboks bygning',
	bilde = {
		param = { 'bilde' },
		property = 'P18',
		tekst = { 'bildetekst' },
		bredde = { 'bildestørrelse' },
	},
	rader = {
		{ overskrift = 'Beliggenhet', id = 'hode_sted' },
		{
			id = 'kommune',
			label = 'Område',
			param = { 'kommune', 'sted' },
			wikidata = { property = 'P131', velg = 'beste', format = 'lenke', kilde = 'vis' },
		},
		{ overskrift = 'Bygning', id = 'hode_bygning' },
		{
			id = 'arkitekt',
			label = 'Arkitekt',
			param = { 'arkitekt' },
			wikidata = {
				property = 'P84',
				velg = 'alle',
				format = 'lenke',
				kilde = 'vis',
				liste = { unik = true, vis = 5 },
			},
		},
		sted.grunnlagt(), -- Bruk raden for opprettelsesdato (P571).
		{
			id = 'hoyde',
			label = 'Høyde',
			param = { 'høyde' },
			wikidata = { property = 'P2048', velg = 'beste', format = 'mengde', kilde = 'krev', konflikt = 'beste_kilde' },
		},
		sted.nettsted(),
	},
	-- Denne kategoriregelen gjelder hele infoboksen.
	kategorier = {
		{ regel = 'bygningSted', property = 'P131', kart = { Q585 = 'Bygninger i Oslo' } },
	},
}
```

### Verv i biografier

`person.vervBlokker()` i [person.lua](../wiki/Modul/Infoboks/felles/person.lua) viser verv fra Wikidata (P39) når artikkelen ikke har egne `verv1`, `verv2` …

* **Ett verv, én overskrift.** Utsagn om samme verv samles under én overskrift. To perioder som statsminister blir altså to periodelinjer under «Norges statsminister», nyeste først. Har vervet en organisasjon (P2389), står den i overskriften: «partileder i Arbeiderpartiet».
* **Sammenhengende perioder slås sammen.** Starter en periode dagen etter (eller samme dag som) den forrige slutter, og valgkrets og gruppe er de samme, blir de én linje: «1. oktober 1993 – 30. september 2017». Perioder med regjering (P5054) eller en egen rolle (P2868) slås aldri sammen.
* **Under hver periode** vises regjering, forgjenger, etterfølger, valgkrets og gruppe. Rollen står i parentes etter perioden. Datoene vises så nøyaktig som Wikidata har dem.
* **Rekkefølge og antall.** Foretrukne verv kommer først, deretter vervet som sist startet. De første `maksVerv` (standard 8) vervene vises i sin helhet. Resten står i en sammenslått liste med navn og årstall under «og N til». Ingen verv forsvinner.

### Bilde og kart

`bilde` bestemmer hvilke parametre som gir bildet, bildeteksten, bredden og alt-teksten. Når bildet kommer fra Wikidata og malen ikke har fått en alt-tekst, bruker infoboksen navnet på elementet. Bildeteksten vises allerede under bildet, så den gjentas ikke i alt-teksten. En signatur fra Wikidata får alt-teksten «Jens Stoltenbergs signatur». Et lokalt bilde uten alt-tekst får ingen automatisk tekst, fordi modulen ikke vet hva bildet viser.

Med `kart = {}` (eller `kart = true`) får infoboksen en rad med koordinater og et kart fra Kartographer nederst. Kommuneinfoboksen bruker `kart = { standardZoom = 8 }`. Du kan endre egenskapen (`property`, standard P625), parameternavnene (`param`, `lat`, `lon`, `bilde`, `tekst`, `zoom`) og `standardZoom`. Se [kart.lua](../wiki/Modul/Infoboks/felles/kart.lua). Himmelretningene i koordinatene står under `koordinater` i i18n.json.

### Hva betyr innstillingene på raden?

* `id` gir raden et fast navn. Andre skjemaer kan vise til dette navnet når de arver raden. Det brukes også i `uten_ref`.
* `label` er teksten leseren ser. Bruk `flertall` hvis teksten skal endres når det er flere verdier.
* `param` angir hva bidragsyteren kan skrive i malen. I eksemplet er `kommune` hovednavnet og `sted` et alternativt navn. Bruk `rad.felt` når en rad har flere selvstendige felt, som fødselsdato og fødested.
* `wikidata` beskriver hva modulen skal hente når feltet står tomt. I eksemplet viser vi alle arkitektene, men bare én høyde. Høyden må ha en kilde.

| Innstilling under `wikidata` | Hva gjør den? |
| --- | --- |
| `property` | Velger egenskapen, for eksempel P84 for arkitekt. |
| `hvor` | Setter vilkår før utvalget. Med `{ P582 = false }` utelates utsagn med sluttdato. «Ukjent verdi» teller som en oppgitt sluttdato, «ingen verdi» som en manglende sluttdato. |
| `velg` | Bruk `'beste'`, `'alle'`, et antall eller en datoregel som `{ nyeste = 'P585' }` eller `{ eldste = 'P580' }`. Antallet gjelder per gruppe. Med 0 vises ingen utsagn. |
| `kilde` | `'vis'` gir fotnote hvis mulig. `'krev'` utelater verdier uten brukbar kilde. `'skjul'` skjuler fotnoten. |
| `konflikt` | `'beste_kilde'` velger én verdi. `'vis_alle'` viser de ulike verdiene. `'skjul'` skjuler feltet. Konflikten kan fortsatt registreres i en vedlikeholdskategori. |
| `liste` | Med `{ unik = true, vis = 5 }` fjernes gjentakelser og leseren ser først fem oppføringer. Se [liste.lua](../wiki/Modul/Infoboks/liste.lua) for sortering. |
| `format` | Velger hvordan verdien skal vises. Prøv `'lenke'` for en arkitekt, `'mengde'` for høyde eller `'dato'` for en åpningsdato. |

To meter og to centimeter er ulike verdier. Modulen sammenligner både tall og enhet uten å regne om mellom enhetene.

Se [formater.lua](../wiki/Modul/WikidataKjerne/formater.lua) for flere formater, blant annet `lenke med periode`, `lenke med år`, `tall med år`, `areal`, `varighet`, `år`, `tekst`, `url` og `bilde`. [Rødlistestatus](../wiki/Modul/Rodliste_Wikidata.lua) er et eksempel på et format for et bestemt fagområde.

### Gjenbruk et skjema

[Forfatterinfoboksen](../wiki/Modul/Infoboks/forfatter.lua) tar utgangspunkt i `arver = 'biografi'`. Den fjerner raden for embete og legger til blant annet språk etter beskjeftigelse. Bruk `fjern`, `leggTil` med `etter` eller `foran`, og `endre` for å tilpasse radene. Infobokser kan bare arve i ett ledd.

Når en person har flere roller, kan artikkelen få med tilleggsfelt fra flere skjemaer med `|blokker=politiker, forfatter`. Rader med samme ID tas bare med én gang. Navnet på en blokk må være et skjemanavn med bare bokstavene a–z, tall og understrek (mellomrom blir til understrek), eller et av aliasene i `BLOKK_ALIAS` i motoren. Et ukjent navn gir et varsel og ignoreres.

[Infoboksmodulen](../wiki/Modul/Infoboks/motor.lua) sjekker skjemaet med [definisjon.lua](../wiki/Modul/WikidataKjerne/definisjon.lua). Skriver du `lable` i stedet for `label`, eller `kilde = 'kanskje'`, får du en advarsel i forhåndsvisningen og på dokumentasjonssiden. Rader med `bygger` kan ha egne innstillinger.

### Legg til kategorier

Du kan knytte en regel til en rad med `rad.kategori` eller til hele skjemaet med `skjema.kategorier`. [Kategorimodulen](../wiki/Modul/WikidataKjerne/kategori.lua) kan blant annet gjøre følgende.

* Finne kategorien for tidligere studenter via P3876 på lærestedet, eller hovedkategorien via P910. Bruk `bareFor` for å avgrense regelen til bestemte elementer.
* Følge P171 til en overordnet taksonomisk gruppe eller P131 til et større geografisk område. Bruk `oppover` og `maksDybde` for å begrense søket. Med `stoppVedForste = true` stopper søket ved første treff.
* Bruke en kategori du selv har angitt i `kart` eller `mal`. Kontroller at kategorien finnes. Ved oppslag av et kategorielement må det ha en lenke til den lokale wikien.

Prøv kategoriene i artikkelnavnerommet med sidens eget element. En annen Q-ID eller `kategorier=nei` kan slå av automatisk kategorisering.

### Kontroller utseendet

Bruk klassene som begynner med `.ib-` i [styles.css](../wiki/Modul/Infoboks/styles.css) for infobokser, og `.wd-` i [Tabell/styles.css](../wiki/Modul/Tabell/styles.css) for tabeller, medaljer og etterfølgerbokser. La overskrifter og celler arve tekstfargen fra Codex-variablene og angi en reservefarge. Unngå `var()` i `border-color`/`margin`/`padding` (avvises av TemplateStyles). Prøv en skjermbredde under 640 piksler og mørk modus med `?vectornightmode=1` og `?minervanightmode=1`.

## Endre datosidene

[Datoside/typer.lua](../wiki/Modul/Datoside/typer.lua) styrer seksjoner, klasser og ordlyd. Endringer der slår gjennom på alle datosider uten at datasidene må lages på nytt.

* **Klasser og typer.** `klasser` knytter en Wikidata-klasse til en type, for eksempel `Q5 = 'person'`, samt katastrofer, ulykker, traktater, lover, folkeavstemninger, videospill og musikalske komposisjoner. En klasse som ikke står i listen, slås opp oppover i P279 til modulen treffer en kjent klasse. `maksKlasseoppslag` og `maksDybde` begrenser oppslagene per side. Bruk `feilsøk=ja` på en datoside for å se hvilken type hver klasse fikk.
* **Seksjoner.** Et treff havner i den første seksjonen i `seksjoner` der både typen og egenskapen passer. `nøkkel` er også navnet på parameteren for manuelt innhold, for eksempel `{{Datoside|priser=…}}`.
* **Kvalifikatordatoer.** En dato som er kvalifikator, for eksempel tiltredelsen `P39:P580`, vises bare når den står både i `kvalifikatorer` og i en seksjon. Spørringen på datasiden må også returnere nøkkelen. Ellers kommer den aldri med i listen.
* **Ordlyd.** `egenskaper` gir verbet for en hovedverdi («ble født», «ble oppdaget» for `P575`), og `tekst` under `kvalifikatorer` gir setningen for en kvalifikatordato. `$verdi` er verdien på utsagnet. For `verk` legger [Datoside/annet.lua](../wiki/Modul/Datoside/annet.lua) til opphavsperson fra `P50`/`P57`/`P175`.

**Kalender, ukenummer og merkedager.** [Datoside/kalender.lua](../wiki/Modul/Datoside/kalender.lua) og [kalender.json](../wiki/Modul/Datoside/kalender.json) håndterer skille mellom juliansk og gregoriansk kalender ut fra `julianskSkille` i [sprak.json](../wiki/Modul/WikidataKjerne/data/sprak.json) (`1700-03-01` for `nb`/`nn`, `1582-10-15` for `en`). År 1700 hadde 355 dager i Danmark-Norge (18. februar etterfølges direkte av 1. mars som dag 50; 19.–28. februar avvises). Innledningen lenker til kalendersystemet for julianske datoer og gregorianske datoer til og med `kalenderLenkeTil` (standard `1799` i [Datoside/typer.lua](../wiki/Modul/Datoside/typer.lua)); lenken til årsdagen (`[[10. april|årsdag]]`) ligger i navigasjonslinjen øverst (eller som `''Se også …''` når `navigasjon=nei`). Påskedag og bevegelige helligdager regnes ut i Lua (inkludert historiske dager som 3. påskedag før 1770), mens faste helligdager (f.eks. 17. mai fra 1814, 1. mai fra 1947) og primstavens merkedager ligger i `kalender.json`. I tillegg leser modulen den felles Listeria-siden `Mal:Wikidataindeks/v1/merkedager` (`merkedagside` i `Datoside/typer.lua`, én rad per kalenderdag for `P837`), filtrerer bort elementer som allerede er oppført med `qid` eller tittel i `kalender.json`, og sjekker start- og sluttår (`P571`/`P580` og `P576`/`P582`) mot året på datosiden. Alt dette kan skjules med `merkedager=nei`. ISO-ukenummer vises automatisk for gregorianske datoer fra og med 1973 (`uke=nei` skjuler; `uke=ja` viser på tidligere gregorianske datoer). Spørringen henter både gregorianske (`Q1985727`) og julianske (`Q1985786`) datoer; i overgangsperioden (1582–1918) merkes utsagn i motsatt kalender med `(jul.)` eller `(greg.)`.

## Lag eller endre en tabell

Se på [verv.lua](../wiki/Modul/Tabell/verv.lua). Hvert utsagn om et verv (P39) gir en rad. Selve vervet er hovedverdien. Fra- og tildatoene er kvalifikatorer på utsagnet. Kolonnen «Fra» brukes også til å sortere radene med nyeste verv først.

```wikitext
{{#invoke:Tabell/motor|vis|verv}}
{{#invoke:Tabell/motor|dok|verv}}
```

Det første kallet viser tabellen. Det andre forklarer hvor opplysningene kommer fra, og viser eventuelle feil i definisjonen. Se [Tabell/motor.lua](../wiki/Modul/Tabell/motor.lua) for alle innstillingene. Alle tabeller støtter `|merknader=` med én kommentar per linje:

* `utsagn-ID: tekst` – festes til et bestemt utsagn (f.eks. `Q1$abc: Fungerende`)
* `QID (ÅÅÅÅ): tekst` – festes til elementets rad som starter i oppgitt år
* `QID: tekst` – festes til elementets rad(er)
* `1941–1945: tekst` eller `1941: tekst` – egen merknadsrad i tidslinjen

Kolonnen «Merknad» vises bare når det finnes merknader som brukes, og ubrukte merknader gir et varsel i forhåndsvisningen.

| Hva vil du hente? | Innstilling i kolonnen |
| --- | --- |
| Selve vervet | `verdi = { hoved = true }` |
| Datoen da personen tiltrådte | `verdi = { kvalifikator = 'P580' }` |
| Bilde av personen som utsagnet står på | `verdi = { element = true, egenskap = 'P18' }` |
| Landet som er oppgitt på elementet for vervet | `verdi = { hoved = true, egenskap = 'P17' }` |

Tabeller kan arve fra andre definisjoner med `arver`. Med `deltabeller` kan du lage én tabell per heat. Med `dynamisk` kan du lage én kolonne per forsøk. Se [idrettseksemplene](../sports/README.md) og [funksjonene for idrett](../wiki/Modul/Tabell/format/sport.lua). Bruk `data-sort-value` for at leseren skal kunne sortere datoer, tall og tider etter verdien som ligger bak teksten.

### Når radene må hentes fra flere elementer

En ordførerliste står gjerne i artikkelen om kommunen, mens opplysningene om vervene ligger på personene. I [ordførertabellen](../wiki/Modul/Tabell/ordforere.lua) finner `rader.kilde` personene og vervene. Deretter kan `rader.behandle` slå sammen perioder og legge til merknader. Begge funksjonene ligger i [embete.lua](../wiki/Modul/Tabell/format/embete.lua).

For andre embeter enn ordførere kan du bruke den generelle [Tabell/embete.lua](../wiki/Modul/Tabell/embete.lua) (`{{#invoke:Tabell/motor|vis|embete|qid=Q…}}`), som godtar både direkte embete-Q-ID og `vervEgenskap` (f.eks. `P1313` eller `P2388`), samt eksplisitte `elementer=Q1,Q2,…` (komma- eller mellomromseparert).

Personene kan komme fra to slags datasider. Den anbefalte er én felles [Wikidataindeks v1-side](indeksformat.md#én-side-for-mange-verv) for alle ordførerverv, `Mal:Wikidataindeks/v1/P39/klasse/Q87008012`. Tabellen finner vervet til kommunen via P1313 (tittel for politisk øverste leder) og leser bare den gruppen. Den andre er den gamle `Mal:Ordførerliste/data`. Uten `data=` brukes den felles siden så snart den finnes. Ellers brukes den gamle. Tabellen blir lik med begge, så du kan bytte uten å endre artiklene. Mangler kommunen P1313, får du en feilmelding og vedlikeholdskategorien for ordførerlister.

Prøv `{{#invoke:Tabell/motor|vis|ordførere}}` i en kopi av «Mal:Ordførerliste». Sjekk parametrene `kommune`, `data`, `merknader`, `rediger` og `tittel`. For bibliografier, utgaver og bygninger brukes [samling.lua](../wiki/Modul/Tabell/format/samling.lua) og [datasidene](pilot.md) i stedet.

## Etterfølgerboks og eksterne lenker

* **[Etterfølgerboks](../wiki/Modul/Etterfolgerboks.lua)** (`{{Etterfølgerboks}}`): Leser personens `P39`-utsagn med `P1365` (forgjenger) og `P1366` (etterfølger), slår sammen sammenhengende perioder i samme embete, støtter `embete=`, `klasse=`, `alle=ja`, `kun_kildebelagt=ja`, `referanser=nei`, `utelat=`, `utelat_hendelse=` og `merknader=`, og merker åpne verv for levende personer som *Sittende*. Bruker `Modul:Tabell/styles.css`.
* **[Wikidatalenker](../wiki/Modul/Wikidatalenker.lua)** (`{{Wikidatalenker}}`): Leser grupperte autoritative identifikatorer fra [Wikidatalenker/data.json](../wiki/Modul/Wikidatalenker/data.json) (`oppslagsverk`, `registre`, `kultur`, `idrett`) pluss offisielt nettsted (`P856`), og gjenbruker `kilde.hentEgenskapMetadata` for `P1630`-lenkemaler og URL-sikkerhet.
* **BLP-kildekrav:** `blpKrevKilde` i [Infoboks/biografi.lua](../wiki/Modul/Infoboks/biografi.lua) er bevisst slått av som standard inntil det er konsensus på `no.wikipedia.org`.

## Når du endrer Lua-koden

* **Hent bare det du trenger.** Bruk [WikidataKjerne](../wiki/Modul/WikidataKjerne.lua) og [oppslag](../wiki/Modul/WikidataKjerne/oppslag.lua). Velg `hentBesteUtsagn` for beste rang, `hentAlleUtsagn` for historikk og `hentEtikettMedSpraak` for tekst og språk. Med `mw.wikibase.getEntity()` eller `getEntityObject()` registrerer Wikibase bruk av hele elementet. Da kan selv en uvedkommende endring føre til at siden bygges på nytt.
* **Behold utsagnet til fotnoten er laget.** [snak.lua](../wiki/Modul/WikidataKjerne/snak.lua) leser verdier som allerede er hentet. Bruk `kjerne.snakBelop` for å bevare desimalene i en mengde og `kjerne.snakTall` for å regne med tallet. `kjerne.kvalifikatorVerdi(utsagn, 'P585')` leser første tidspunkt. Bruk `kjerne.kvalifikatorer` hvis flere kan være aktuelle.
* **Skill tekst fra wikikode.** Bruk `rensTekst` for tekst i wikitekst, `rensAttributt` for HTML-attributter, `rensFilnavn` for fil-/kategorinavn og `tryggUrl` for adressen i en ekstern lenke. Dette gjelder også i fotnoter. `kilde.erGyldigHttpUrl` avviser alt annet enn `http://` og `https://`.
* **Bruk felles datoregler.** [dato.lua](../wiki/Modul/WikidataKjerne/dato.lua) henter dagens dato i UTC og tar hensyn til kalender og presisjon. `beregnAlder` trenger full dato. I biografier regnes alder ved død ut fra en lokal dødsdato bare når den er en ren dato som «23. januar 1944». Tekst fra maler som allerede viser alder, eller tekst med parentes, får ingen ekstra alder. `erLevendePerson` bruker blant annet en grense på 115 år. Se [navn.lua](../wiki/Modul/WikidataKjerne/navn.lua) for stedsnavn som har endret seg over tid.
* **Bruk språkprofilen for tekst som varierer med språk.** Månedsnavn, tiår, århundrer, årtusener og `julianskSkille` kommer fra [sprak.json](../wiki/Modul/WikidataKjerne/data/sprak.json) og innholdsspråket. Flere verdier i løpende tekst slås sammen med `mw.text.listToText`, som gir «A, B og C» på bokmål.
* **Legg nye formater i modulen for fagområdet.** En funksjon med argumentene `(snak, opt)` kan brukes både på hovedverdien og på en kvalifikator. Hele utsagnet ligger i `opt.utsagn`. Send funksjonene med i `opt.formatere`.
* **Sjekk at koden virker i Lua 5.1.** Bruk lokale variabler, skriv `\127` i stedet for `\x7f`, unngå UTF-8-tegn i tegnklasser (`[...]`), og bruk parenteser rundt `s:gsub(...)` når bare første returverdi skal sendes videre. Bygg tabellen med `mw.html`. Hold TemplateStyles og kategorilenker utenfor tabellen.

## Vanlige varsler i forhåndsvisningen

Varslene vises bare for den som forhåndsviser. De fleste peker på data som ikke er entydige, ikke på feil i malen.

| Varsel | Hva betyr det? | Hva kan du gjøre? |
| --- | --- | --- |
| «Kunne ikke avgjøre tidspunktet for N utsagn …» (lister) eller «Kunne ikke tidfeste N utsagn …» (datosider) | Start, slutt eller tidspunkt mangler, er for grovt eller står i en annen kalender. Treffet er utelatt. | Åpne elementet i lenken og kontroller datoene på utsagnet. |
| «Flere utsagn passer for N elementer …» | Med `rad=element` passet mer enn én periode. | Bruk `rad=utsagn`, eller skjul én periode med `utelat_hendelse`. |
| «Wikidataindeks: utdatert dataside …» | Fristen i `gyldig_til` er passert. | Kontroller at boten har oppdatert siden. |
| «fant ikke datasiden …», «feil antall nøkler» o.l. | Datasiden mangler eller er ufullstendig. Hele det automatiske utvalget stopper. | Kontroller sidetittelen og siste botkjøring. Se [indeksformatet](indeksformat.md#tom-skadet-eller-gammel). |
| «Ukjent parameter «x» i …» | Malen kjenner ikke parameteren. Artikkelen havner også i en vedlikeholdskategori. | Rett stavemåten, eller legg parameteren i skjemaet. |
| «Mangler entydig delegasjon …» | En medalje mangler eller har flere nasjoner (P1268). Den telles ikke i landstabellen. | Legg inn tilhørighet for konkurransen på utsagnet. |

## Sjekk endringene lokalt

Følg [oppsettet i README](../README.md#quickstart) først. Kjør kommandoene fra prosjektmappen. De tre første oppdaterer henholdsvis malene med oppskrifter, dokumentasjonen for de øvrige malene og eksportmappen (`export/InfoboksV2`, med `Datoside` uten prefiks og `Infoboks` → `InfoboksV2`). Se gjennom endringene med `git diff`.

```sh
python tools/recipes.py
python tools/generate_templatedata.py
python tools/export_nowiki_demo.py
python tools/sync_nowiki.py --dry-run
python tools/generate_templatedata.py --check
python -m pytest -v
python tools/compare_nowiki.py --offline-demo --out reports/offline.html
```

Med nettilgang kan du bytte ut `--offline-demo` med `--articles "Henrik Ibsen" "Edvard Munch" "Oslo"` og lagre rapporten som `reports/live.html`. For en ny tabell kan du lagre et eget [utdrag fra Wikidata](../tools/hent_wikidata_utdrag.js) under `tests/data/`. Se [test_tabell_eksempler.py](../tests/test_tabell_eksempler.py) for hvordan du leser det inn.
