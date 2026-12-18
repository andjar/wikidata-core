# Vedlikeholderguide: Felles infoboksplattform og `Modul:WikidataKjerne`

> Begynn med [oppskrifter uten Lua](oppskrifter.md). Se også [prøvedrift og tilbakeføring](pilot.md) og [teknisk oversikt](architecture.md).

Denne guiden forklarer hvordan infoboks- og Wikidata-plattformen for norsk Wikipedia er bygd opp, og hvordan du bruker den til å lage og vedlikeholde infobokser, tabeller og brødtekstmaler. Pilotversjonen dekker biografi, forfatter, person med verv, norsk kommune, bygning og bok. Motoren er laget for å kunne ta imot flere familier (film, organisasjon, art osv.), men disse er ikke prøvd ennå.

Guiden er delt i **tre nivåer** etter hvor mye du trenger å kunne:

| Nivå | For hvem | Du endrer |
| :--- | :--- | :--- |
| 1 | Redaktører som vil justere praksis | JSON-filer (tekst, kategorier, kilderangering) – ingen Lua |
| 2 | Malvedlikeholdere | Skjemaer for infobokser og tabeller – enkel, deklarativ Lua |
| 3 | Modulutviklere | Selve kjernen og motorene |

Vil du bare lage en mal, holder det med [oppskriftene](oppskrifter.md).

---

## Slik henger hele plattformen sammen

Enten en mal handler om en kommune, en bygning, en film eller en person, følger alle den samme enkle flyten – med **ett `#invoke`-kall per infoboks**:

1. **Malen** (f.eks. `Mal:Infoboks biografi` eller `Mal:Infoboks norsk kommune`) er bare én linje, `{{#invoke:Infoboks/motor|vis|biografi}}`, som ber motoren tegne riktig skjema.
2. **Skjemaet** (under `Modul:Infoboks/<navn>`) er en enkel, deklarativ liste over hvilke rader og seksjoner boksen består av, hva feltene heter lokalt, og hvordan manglende felt eventuelt hentes fra Wikidata.
3. **Fellesmotoren** ([motor.lua](../wiki/Modul/Infoboks/motor.lua)) leser artikkelparametrene i én gjennomgang, lar lokale verdier gå foran Wikidata, advarer mot ukjente parameternavn, kobler inn stilarket ([styles.css](../wiki/Modul/Infoboks/styles.css)) og bygger én ryddig HTML-tabell (Parsoid-ren, uten wikitekst-hacks).
4. **Wikidata-kjernen** (`Modul:WikidataKjerne/*`) utfører smale Wikidata-oppslag, formaterer tall/datoer/stedsnavn, løser konflikter mellom motstridende påstander, genererer kategorier og lager sammenslåtte CS1-referanser for `== Referanser ==`.
5. **Policyfilene** (`Modul:WikidataKjerne/data/*.json`) samler norsk språkdrakt, kilderangering, datolenking og på/av-brytere på ett sted.

### Oversikt over filene

| Område | Fil / plassering | Ansvar |
| :--- | :--- | :--- |
| Redaksjonell policy og språk | [i18n.json](../wiki/Modul/WikidataKjerne/data/i18n.json), [kildescore.json](../wiki/Modul/WikidataKjerne/data/kildescore.json) | Norsk tekst, kategoribrytere, datolenking og kilderangering |
| Infoboksmotor og visning | [motor.lua](../wiki/Modul/Infoboks/motor.lua), [liste.lua](../wiki/Modul/Infoboks/liste.lua), [styles.css](../wiki/Modul/Infoboks/styles.css) | Felles rendring, overstyring, lister, mørk modus og mobilvisning |
| Infoboksskjemaer | `wiki/Modul/Infoboks/*.lua` (f.eks. [biografi.lua](../wiki/Modul/Infoboks/biografi.lua), [norsk_kommune.lua](../wiki/Modul/Infoboks/norsk_kommune.lua)) | Radoppsett for hver enkelt infoboksfamilie |
| Delte feltgrupper | [person.lua](../wiki/Modul/Infoboks/felles/person.lua), [sted.lua](../wiki/Modul/Infoboks/felles/sted.lua), [filtre.lua](../wiki/Modul/Infoboks/felles/filtre.lua) | Gjenbrukbare byggesteiner (fødsel/død, folketall, filtre m.m.) |
| Wikidata-kjernen | [WikidataKjerne.lua](../wiki/Modul/WikidataKjerne.lua), [utvalg.lua](../wiki/Modul/WikidataKjerne/utvalg.lua), [kilde.lua](../wiki/Modul/WikidataKjerne/kilde.lua), [dato.lua](../wiki/Modul/WikidataKjerne/dato.lua), [navn.lua](../wiki/Modul/WikidataKjerne/navn.lua), [kategori.lua](../wiki/Modul/WikidataKjerne/kategori.lua), [formater.lua](../wiki/Modul/WikidataKjerne/formater.lua), [snak.lua](../wiki/Modul/WikidataKjerne/snak.lua), [definisjon.lua](../wiki/Modul/WikidataKjerne/definisjon.lua) | Spørremotor, konfliktløsning, kildesyntese, datoer, historiske navn, kategorier, verdiformatering, kvalifikatorlesing og felles lasting/kontroll av definisjoner |
| Tabellmotor | [Tabell/motor.lua](../wiki/Modul/Tabell/motor.lua), [Tabell/format/sport.lua](../wiki/Modul/Tabell/format/sport.lua), definisjoner i `wiki/Modul/Tabell/*.lua` | Deklarative Wikidata-tabeller (se [sports/README.md](../sports/README.md)) |
| Frittstående brødtekst/overgangsmaler | [Befolkning.lua](../wiki/Modul/Befolkning.lua), [Rodliste_Wikidata.lua](../wiki/Modul/Rodliste_Wikidata.lua) | `{{Befolkning}}`, `{{Wikidata-kilde}}` og domeneeksempel (rødliste i taksoboks) |

---

## Nivå 1: Redaksjonelle innstillinger (kun JSON – ingen Lua)

Faktadata som tidligere måtte vedlikeholdes i store manuelle tabeller – nettadresser til oppslagsverk (`P1630`), tilknyttet kildeverk (`P9073`), utgiver (`P123`), språknavn (`mw.language.fetchLanguageName`) og forkortelser (`P1813`) – hentes i hovedsak fra Wikidata og MediaWiki.

JSON-filene under `Modul:WikidataKjerne/data/` inneholder derfor først og fremst redaksjonell praksis og norsk brukergrensesnitt. Unntaket er en liten hurtigtabell (`vanligeAutoriteter` i `kildescore.json`) med URL-mønstre for de mest brukte ID-egenskapene. Den sparer oppslag, men går foran det som står på Wikidata. Kontroller mønstrene mot P1630 når du oppdaterer filen.

### 1.1 `i18n.json` – tekst, kategorier og policybrytere

I [i18n.json](../wiki/Modul/WikidataKjerne/data/i18n.json) styrer du:

* **Navn på sporings- og artikkelkategorier (`"kategorier"`):**
  Endre kategorinavnet direkte (uten prefikset `Kategori:`), eller sett verdien til `""` for å slå av en kategori over hele wikien – inkludert `"motstridendeWikidata"` (`Artikler med motstridende opplysninger på Wikidata`).
* **Datolenking i infobokser (`"dato.lenking"`):**

| Verdi for `"dato.lenking"` | Dato som har egen artikkel (22. juli 2011) | Dato uten egen artikkel (12. desember 1863) |
| :--- | :--- | :--- |
| `"ingen"` *(standard)* | `22. juli 2011` | `12. desember 1863` |
| `"spesifikk_hvis_finnes"` | `[[22. juli 2011]]` | `12. desember 1863` *(unngår rødlenker)* |
| `"spesifikk"` | `[[22. juli 2011]]` | `[[12. desember 1863]]` |
| `"dag_og_aar"` | `[[22. juli]] [[2011]]` | `[[12. desember]] [[1863]]` |

  *Merk:* Datoer i referanselisten (`Besøkt ...`, `Arkivert ...`) berøres aldri – de forblir alltid rene og ulenkede.

* **Automatiske artikkelkategorier (`"automatiskeKategorier"`):**
  ```json
  "automatiskeKategorier": {
  	"foedslerOgDoedsfall": true,
  	"almaMater": false,
  	"parti": false,
  	"embete": false,
  	"takson": false
  }
  ```
  Når en bryter står som `false`, hoppes regelen over *før* det gjøres et eneste Wikidata-oppslag (null ytelseskostnad mens den er avslått).

### 1.2 `kildescore.json` – prioritering og konflikthåndtering av kilder

I [kildescore.json](../wiki/Modul/WikidataKjerne/data/kildescore.json) betyr **lavere tall høyere prioritet**:

* `"maksKilder"` / `"maksKilderProsa"`: Antall kilder per påstand i infobokser og i brødtekst (standard `1`).
* `"domeneScore"`: Poeng per domene eller TLD (`ssb.no: 1`, `snl.no: 2`, generiske `.com`: `16`).
* `"enhetScore"`: Poeng per kildeverk/utgiver på Wikidata (`Q2367019` SSB: `1`, `Q36578` GND: `35`).
* `"spraakScore"`: Poeng per kildespråk (`nb`/`nn`: `1`, `da`/`sv`: `5`, `en`: `10`).
* `"ekskluderEgenskaper"`, `"ekskluderDomener"`, `"ekskluderEnheter"`: Blokkerer sirkulære eller uønskede kilder (`P143` «importert fra Wikipedia», Wikipedia-adresser og meta-kataloger som VIAF `Q54919`).

#### Hvordan løses motstridende verdier på Wikidata?

Når samme egenskap har flere *ulike* verdier med forskjellig kilde:

1. **Wikidata-rang går først:** `preferred` slår alltid `normal` (og `deprecated` ignoreres alltid).
2. **Best kilde vinner innenfor samme rang og dato:** En påstand *med* gyldig kilde slår alltid en ukildebelagt påstand; står flere kildebelagte påstander mot hverandre, vinner den med lavest poengsum fra `kildescore.json`.
3. **Konflikter flagges automatisk:** Dersom ≥ 2 *ulike* verdier konkurrerer på samme øverste rang/dato, settes vedlikeholdskategorien `"motstridendeWikidata"`. Hvis flere kilder bare bekrefter *samme* verdi, brukes beste kilde uten konfliktflagg.

---

## Nivå 2: Lage nye infobokser, endre felt og styre kategorier

### 2.1 Bygge en helt ny infoboksfamilie (f.eks. bygning, film, organisasjon)

En ny infoboksfamilie trenger bare én linje i `Mal:<Navn>` (`{{#invoke:Infoboks/motor|vis|bygning}}`) og et kort skjema i `Modul:Infoboks/bygning`. Trenger du ingen egne byggesteiner, kan du i stedet bruke [`Modul:WikidataOppskrift`](oppskrifter.md) direkte i malen, uten Lua. Slik kan et fullstendig skjema for bygninger se ut:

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
			label = 'Kommune',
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
		sted.grunnlagt(), -- gjenbruker Opprettet/Innviet (P571)
		{
			id = 'hoyde',
			label = 'Høyde',
			param = { 'høyde' },
			wikidata = { property = 'P2048', velg = 'beste', format = 'mengde', kilde = 'krev', konflikt = 'beste_kilde' },
		},
		sted.nettsted(),
	},
	-- Valgfrie skjema-overgripende kategoriregler:
	kategorier = {
		{ regel = 'bygningSted', property = 'P131', kart = { Q585 = 'Bygninger i Oslo' } },
	},
}
```

### 2.2 Viktige innstillinger på hver rad

* `id`, `label` / `flertall`, `param`: Internt navn (brukes ved arv og `|uten_ref=`), etikett i tabellen, og lokale artikkelparametre (første navn er hovedparameter i TemplateData, resten blir aliasser).
* `wikidata.velg`: `'beste'`, `'alle'`, antall (`3`), eller `{ nyeste = 'P585' }` / `{ eldste = 'P580' }`.
  Antallet gjelder per gruppe. Med `velg = 0` blir ingen utsagn vist.
* `wikidata.konflikt` *(valgfri strategi ved uenige kilder på enkeltverdier)*:
  * `'beste_kilde'` *(standard)* — Viser verdien fra den høyest rangerte kilden.
  * `'vis_alle'` — Viser alle konkurrerende distinkte verdier i en liste med hver sin fotnote.
  * `'skjul'` — Skjuler feltet hvis uenige kilder gir tvetydig resultat (mens artikkelen likevel spores i `motstridendeWikidata`).

  Ved sammenligning av mengder teller både tall og enhet. To meter og to centimeter er ulike verdier. Motoren omregner ikke enhetene.
* `wikidata.format`: Standardformaterere som `'lenke'`, `'lenke med periode'`, `'lenke med år'`, `'etikett'`, `'tekst'`, `'tall'`, `'tall med år'`, `'mengde'` (tall med enhet), `'areal'`, `'varighet'` (sekunder som «3:09,62»), `'dato'`, `'år'`, `'monolingual'`, `'url'`, `'bilde'` og `'adjektiv'` – pluss domenespesifikke utvidelser som `'rødliste'` (se [formater.lua](../wiki/Modul/WikidataKjerne/formater.lua) og [Rodliste_Wikidata.lua](../wiki/Modul/Rodliste_Wikidata.lua)).
* `wikidata.hvor`: Krav til kvalifikatorer før utvalget, f.eks. `{ P582 = false }` (bare gjeldende utsagn). `false` betyr at kvalifikatoren ikke finnes, `true` at den finnes. «Ukjent verdi» regnes som at den finnes – en ukjent sluttdato betyr at perioden er over – mens «ingen verdi» regnes som at den mangler.
* `wikidata.kilde`: `'krev'` (vises ikke uten gyldig kilde), `'vis'` (vises alltid med evt. kilde), eller `'skjul'` (ingen fotnote).
* `wikidata.liste`: `{ unik = true, sorter = 'nyeste'|'eldste', foretrukketForst = true, vis = 5 }`.

* **Skrivefeil fanges opp:** Motoren kontrollerer nøklene i skjemaet mot en beskrivelse av lovlige nøkler (`p.SKJEMA` i motor.lua, via [definisjon.lua](../wiki/Modul/WikidataKjerne/definisjon.lua)). En ukjent nøkkel som `lable` eller en ugyldig verdi som `kilde = 'kanskje'` gir en advarsel i forhåndsvisningen og vises øverst på `/dok`-siden. Rader med `bygger` kan ha egne nøkler.

### 2.3 Arve og utvide en eksisterende infoboks

Undermaler trenger ikke å kopiere grunnmalen. De kan arve fra **én** grunnmal (`arver = 'biografi'`; arv i flere ledd er ikke tillatt for infobokser) og bruker `fjern`, `leggTil` (`etter` / `foran`) og `endre` (se [forfatter.lua](../wiki/Modul/Infoboks/forfatter.lua)). Dersom en artikkel kombinerer flere roller (f.eks. en politiker som også er forfatter), legger `|blokker = politiker, forfatter` automatisk til feltene fra de øvrige skjemaene uten dupliserte rader.

### 2.4 Automatiske kategoriregler (`Modul:WikidataKjerne/kategori`)

Enhver rad (`rad.kategori = { ... }`) eller ethvert skjema (`skjema.kategorier = { ... }`) kan deklarere generelle kategoriregler som løses av [kategori.lua](../wiki/Modul/WikidataKjerne/kategori.lua):

* **Direkte kategorikobling fra feltverdi:** Følg f.eks. `P3876` (alumni-kategori på lærested), `P6365` (medlem/politiker-kategori) eller `P910` (hovedkategori), gjerne avgrenset med `bareFor = { 'Q...' }`.
* **Hierarki-klatring (`oppover` + `maksDybde`):** Gå oppover i foreldreledd (f.eks. `P171` for taksonomi eller `P131` for forvaltningsområder) og stopp ved den mest spesifikke eksisterende norske kategorien (`stoppVedForste = true`).
* **Ingen røde kategorier og full av/på-kontroll:** Bare kategorier som har en sitelink til norsk Wikipedia (`nowiki`) legges til (alternativt via eksplisitt `kart` eller `mal`), bare i artikkelnavnerommet, aldri ved overstyrt `|qid=`, og alltid blokkert hvis artikkelen setter `|kategorier=nei`.

### 2.5 Utseende, mørk modus og TemplateData

* **CSS ([styles.css](../wiki/Modul/Infoboks/styles.css)):** Bruk kun `.ib-*`-klasser og Codex fargetokens med trygge reserverte farger. Ikke sett hardkodet tekstfarge på `.ib-tittel`, `.ib-label` eller `.ib-data` (de skal arve farge fra `.ib`), unngå `<small>` i infoboksceller, og test alltid med `?vectornightmode=1`, `?minervanightmode=1` og skjermbredde under `640 px`.
* **TemplateData:** Kjør alltid synkronisering etter endringer i parametre eller skjemaer:
  ```sh
  python tools/generate_templatedata.py
  python tools/generate_templatedata.py --check
  ```

### 2.6 Tabeller fra Wikidata (`Modul:Tabell/*`)

Tabeller lages på samme måte som infobokser: en definisjon under `Modul:Tabell/<navn>` lister radene (`rader = { egenskap = 'P710' }`) og kolonnene (hva hver henter – hovedverdi eller kvalifikator – og med hvilket format), og `{{#invoke:Tabell/motor|vis|<navn>}}` tegner tabellen. Definisjoner kan arve (`arver`), lage én tabell per del av elementet (`deltabeller`) og én kolonne per del (`dynamisk`, f.eks. forsøk). Formater som er særegne for et fagfelt (medaljer, flagg, rekordmerker) ligger i `Modul:Tabell/format/<fagfelt>`. `{{#invoke:Tabell/motor|dok|<navn>}}` viser hva definisjonen gjør og om den har feil. Se [sports/README.md](../sports/README.md) for eksempler.

Enkle eksempler å kopiere: [Tabell/verv](../wiki/Modul/Tabell/verv.lua) (en persons verv, P39, nyeste først) og [Tabell/befolkning](../wiki/Modul/Tabell/befolkning.lua) (folketall over tid, P1082). Kolonner med dato, tall eller varighet får `data-sort-value`, så sorterbare tabeller sorterer etter verdien og ikke teksten.

Kolonner kan også hente fra elementet en verdi peker på, eller fra elementet utsagnet står på: `verdi = { element = true, egenskap = 'P18' }` gir bildet til personen i raden, `verdi = { hoved = true, egenskap = 'P17' }` landet til verdien. Når radene ikke står på sidens eget element, kan en domenemodul (`Modul:Tabell/format/<navn>`) levere dem: en *radkilde* sier hvilke elementer og hvilke hovedverdier som gjelder (`rader.kilde`), og en *behandler* kan slå sammen rader og legge inn merknadsrader (`rader.behandle`). [Tabell/ordførere](../wiki/Modul/Tabell/ordforere.lua) med [Tabell/format/embete](../wiki/Modul/Tabell/format/embete.lua) erstatter `Modul:Ordførerliste` på denne måten; for å bytte, sett `Mal:Ordførerliste` til `{{#invoke:Tabell/motor|vis|ordførere}}` (parametrene `kommune`, `data`, `rediger` og `tittel` virker som før).

For å teste en ny tabell på ekte data: kjør [hent_wikidata_utdrag.js](../tools/hent_wikidata_utdrag.js) i nettleserkonsollen på wikidata.org, lagre utdraget under `tests/data/` og last det med `harness/wikidata_utdrag.py` (se [test_tabell_eksempler.py](../tests/test_tabell_eksempler.py)).

---

## Nivå 3: Kjøreregler for modulutviklere

1. **Aldri bruk `mw.wikibase.getEntity()` (eller `getEntityObject()`):**
   Å laste hele Wikidata-objektet gir bred `X`-sporing i `wbc_entity_usage`, fyller Scribuntos lille hurtigbuffer for entiteter og fører til at artikkelen bygges på nytt ved enhver endring på elementet. Bruk alltid smale funksjoner i [WikidataKjerne.lua](../wiki/Modul/WikidataKjerne.lua) (`hentBesteUtsagn`, `hentAlleUtsagn`, `hentEtikettMedSpraak`, `hentSitelink`, `sjekkInstansAv`).
2. **Aldri bruk `os.date()` direkte til alders- eller foreldelseslogikk utenfor kjernen:**
   Kjernen i [dato.lua](../wiki/Modul/WikidataKjerne/dato.lua) bruker `os.date('!*t')` på ett sted (Scribunto har ikke noe `mw.date`-bibliotek). Den har en fast grense på 115 år for levende personer og viser alder bare når personen regnes som levende. Alder regnes om fra juliansk til gregoriansk kalender når fødsel og død er oppgitt i ulike kalendere. Merk at bruk av `os.date` gjør at siden mellomlagres kortere.
3. **Les og formater verdier gjennom kjernen:**
   Kvalifikatorer leses med `kjerne.kvalifikatorer(utsagn, pid | {pid, …})`, `kvalifikator`, `kvalifikatorVerdi` og `kvalifikatorIder`, og snaks med `snakVerdi`, `snakId`, `snakTall`, `snakBelop` og `snakEnhet` (definert i [snak.lua](../wiki/Modul/WikidataKjerne/snak.lua)), som også `dato` og `navn` bruker). Skriv ikke egne `s.qualifiers[pid]`-løkker. En formater har signaturen `F(snak, opt)` og fungerer dermed både for hovedverdier og kvalifikatorer; `opt.utsagn` er utsagnet. Formatere for ett fagfelt legges i en egen modul og sendes inn som `opt.formatere`; de trenger ikke registreres i kjernen. Tekst fra Wikidata escapes med `kjerne.rensTekst` i wikitekst og `kjerne.rensAttributt` i HTML-attributter. Nettadresser fra Wikidata settes inn med `kjerne.tryggUrl` før de brukes i `[url tekst]` – særlig viktig i fotnoter, der innholdet utvides på nytt. Tall formateres med `kjerne.formaterTall` (beholder Wikidatas siffer).
4. **Lua 5.1 og Parsoid-sikkerhet:**
   Bruk `local` på alt, `\127` (ikke `\x7f`), parenteser rundt `:gsub(...)` inn i funksjoner med flere argumenter, og hold all tabellbygging inne i én `mw.html`-struktur (der `TemplateStyles` og kategorier løftes ut av `<table>`).

### Lokal testing og side-ved-side-sammenligning

Følg [oppsettet i README](../README.md#quickstart) først. Kjør kommandoene fra prosjektroten med det virtuelle miljøet aktivert.

* Kjør hele testsuiten (inkludert `Extension:Cite` og `wbc_entity_usage`-kontroll):
  ```sh
  python -m pytest -v
  ```
* Sammenlign mot ekte artikler og Wikidata på nett (eller bruk `--offline-demo` uten nett):
  ```sh
  python tools/compare_nowiki.py --articles "Henrik Ibsen" "Edvard Munch" "Jens Stoltenberg" "Oslo" "Fjellrev" --out reports/live.html
  ```
* Etter endringer i `wiki/` må InfoboksV2-pakken under `export/` oppdateres, ellers feiler testene:
  ```sh
  python tools/export_nowiki_demo.py
  ```
* Se hvorfor et felt viser det det viser, rett i forhåndsvisningen:
  ```wikitext
  {{#invoke:WikidataKjerne|forklar|felt=befolkning|qid=Q585}}
  ```
  Verktøyet lister alle utsagn på egenskapen og om de ble valgt, utelatt (rang, kvalifikator, manglende kilde) eller mangler verdi.
