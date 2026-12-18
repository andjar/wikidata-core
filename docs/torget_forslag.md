# Forslag til Torget / Tinget: Én felles infoboksplattform og ryddige Wikidata-referanser

> **Utkast til diskusjon.** Tallene i bakgrunnsdelen må kontrolleres og oppdateres med kilde (for eksempel fra Special:MostTranscludedPages og NewPP-rapporten) før forslaget legges fram.

## Bakgrunn: Over 850 infobokser som trenger et enklere fundament

På norsk Wikipedia har vi i dag over **850 infoboksmaler** brukt i mer enn **500 000 artikler** – alt fra biografier, forfattere og politikere til kommuner, bygninger, filmer, selskaper, idrett og arter. Over tid har mange av disse malene vokst seg svært komplekse, med store mengder kopiert wikitekst, utdaterte hjelpeskjemaer og fem ulike måter å hente opplysninger fra Wikidata på.

Bare `{{Infoboks biografi}}` alene (brukt i rundt 218 000 artikler) består i dag av over 100 KB wikitekst, kaller hele 46 separate Lua-moduler per artikkel og har 600 kopierte ekstrarad-parametre (`høyre1..150`, `venstre1..150`, `dobbel1..150` og `4rad1..150`). Det gjør malene både trege (målt til 1,2–2,5 sekunder bare for infoboksen på kjente biografier, mot under 1 sekund for *hele* artikler på svensk og fransk Wikipedia – må måles på nytt) og vanskelige for nye vedlikeholdere å endre uten å ødelegge noe.

**Det vi foreslår er én felles, fleksibel infoboksplattform som gradvis kan erstatte hele spekteret av infobokser på norsk Wikipedia** – inspirert av den deklarative modellen på fransk Wikipedia. I første pilotfase viser vi hvordan den driver fire ulike typer maler (biografier, forfattere, politikere/verv og norske kommuner), samt brødtekstmaler (`{{Befolkning}}`) og enkeltstående felt som norsk rødlistestatus i taksobokser.

**Viktigst av alt:** Ingen eksisterende artikler trenger å skrives om. Moderniseringen skjer bak eksisterende malnavn, og gamle felt og utvidelsesspor fortsetter å fungere.

---

## Hva blir bedre for lesere og bidragsytere?

1. **Én felles motor for alle typer infobokser:**
   I stedet for at hver infoboksfamilie bygger sin egen tabell i hundrevis av linjer wikitekst, beskriver hvert infoboksskjema bare *hvilke rader* boksen skal ha, hva de heter, og eventuelt hvilke opplysninger som kan hentes fra Wikidata. Én felles motor håndterer utseende, mørk modus, mobilvisning, lister, feilvarsling, kategorier og referanser for alle typer artikler.
2. **Enklere å lage og tilpasse spesialbokser:**
   Spesialiserte infobokser (for eksempel *forfatter*, *kommune*, *film* eller *bygning*) trenger verken å kopiere grunnmalen eller bruke kryptiske nummererte spor (`venstre5`/`høyre5`). En boks kan startes helt fra bunnen av på noen få linjer, eller arve en grunnboks og sette inn nye felt ved navn – og én artikkel kan til og med kombinere flere roller via `|blokker = politiker, forfatter`.
3. **Konkrete feil rettes fra dag én:**
   * **Feilsortering under «Q» i dødskategorier:** I dag sorteres biografier feil i `[[Kategori:Dødsfall <dag>]]` fordi `|qv=` ved et uhell havnet inne i kategorilenken. Det rettes.
   * **Kategorier fra feil element:** Når `|qid=` overstyres i en artikkel, legges det ikke til automatiske kategorier.
   * **Tryggere redigering:** VisualEditor-skjemaer (TemplateData) holdes automatisk i takt med koden, og skrivefeil i parameternavn (f.eks. `fødested=` i stedet for `fsted=`) varsles tydelig i forhåndsvisning og spores i vedlikeholdskategori.
   * **Historiske navn og moderne visning:** Stedsnavn og institusjonsnavn kan automatisk bruke riktig historisk navn på tidspunktet for hendelsen (som *Kristiania* lenket til [[Oslo]] før 1925), og stilarket gir full støtte for mørk modus (Vector 2022 og Minerva), mobilskjermer og ikonbasert visning (som norske rødlistediagrammer).

---

## Slik skal Wikidata-referanser fungere – ryddig og uten fotnotestøy

Tidligere diskusjoner på *Tinget* (januar 2024) og *Torget* (november 2025) viste behovet for både etterprøvbare kilder og en ryddig referanseliste. Den felles referansemotoren gjelder likt enten opplysningen står i en personboks, en geografi-/kommuneboks, en kultur-/sakboks eller i brødtekst:

1. **Tre tydelige kildekrav per felt:**
   * **Må ha ekstern kilde (`krev`):** Brukes på tall og vurderinger som krever solid dokumentasjon eller oppdateres jevnlig (for eksempel folketall, areal og norsk rødliste). Mangler ekstern kilde på Wikidata, vises ikke opplysningen fra Wikidata.
   * **Vis verdi og legg ved kilde hvis den finnes (`vis`):** Brukes i overgangsfasen på etablerte infoboksfelt så eksisterende artikler ikke mister innhold over natten. Levende personer uten kilde på Wikidata spores, og enkeltartikler kan strammes inn med `|kun_kildebelagt = ja`.
   * **Ingen fotnote (`skjul`):** Brukes på rene illustrasjons- eller lenkefelt som hovedbilde, signatur, våpenskjold og offisielt nettsted.
2. **Ingen sirkulære kilder eller rene samlekataloger:**
   Opplysninger merket «importert fra Wikipedia», lenker til Wikimedia-prosjekter eller rene ID-kataloger som VIAF godtas aldri som kilder.
3. **Den beste kilden velges (standard maks én per påstand):**
   Norske og nordiske fagkilder (SSB, Store norske leksikon, Norsk biografisk leksikon, Artsdatabanken, Stortinget, Kartverket) prioriteres foran internasjonale registre. Lenkemønstre, utgivere og språknavn leses dynamisk fra Wikidata og MediaWiki, så nye kilder fungerer automatisk.
4. **Ryddige norske fotnoter i `== Referanser ==`:**
   Kilder vises som vanlige norske litteraturhenvisninger (samme stil som `{{Kilde www}}` og `{{Kilde bok}}`). En diskret lenke til Wikidata vises bare for brukere som har slått på visning av Wikidata-lenker (klassen `.showwd`).
5. **Sammenslåing (`^ a b`) både innad i boksen og mot brødtekst:**
   Når samme kilde dekker flere felt (for eksempel fødsel og død fra samme leksikonartikkel), slås fotnotene sammen til én felles oppføring i `== Referanser ==`. Innenfor samme boks samles også fotnoter til samme nettadresse med ulik besøksdato. Mellom infoboks og brødtekstmal (som `{{Befolkning}}`) slås fotnotene sammen når kildeteksten er helt lik, noe den er når begge viser samme utsagn.
6. **Lange lister oversvømmer ikke referanselisten:**
   For felt med mange verdier (verv, utmerkelser, verk, medlemskap osv.) vises de 5 høyest prioriterte/nyeste verdiene åpent, mens resten legges under «og N til» uten ekstra fotnoter i referanselisten.

---

## Hva skjer når ulike kilder på Wikidata er uenige?

I virkeligheten hender det at Wikidata har flere ulike verdier for samme felt – for eksempel to forskjellige fødselsdatoer, ulike folketall samme år, eller motstridende partitilhørighet støttet av ulike kilder. Motoren plukker ikke bare «den første tilfeldig lagrede linjen», men følger fire klare trinn:

1. **Redaktørstyrte valg på Wikidata (rang) går først:** Dersom Wikidata-samfunnet allerede har avgjort saken med *foretrukket rang* (`preferred`), vinner den verdien uten videre støy (mens utdaterte/avviste påstander alltid hoppes over).
2. **Best dokumenterte verdi vinner når flere står likt:** Dersom flere ulike verdier har samme rang (og samme dato der dato brukes, som ved folketall), sorterer motoren dem etter kildekvalitet:
   * En verdi *med* gyldig ekstern kilde vinner alltid over en ukildebelagt verdi.
   * Blant kildebelagte verdier vinner den som har sterkest kilde etter kilderangeringen (for eksempel slår SSB, NBL eller SNL en generell utenlandsk katalog eller en tilfeldig nettside).
3. **Ekte konflikter blir synlige for vedlikehold:** Når to eller flere *ulike* verdier står likt i rang og dato, merkes artikkelen automatisk i vedlikeholdskategorien `Artikler med motstridende opplysninger på Wikidata` så noen kan se på den. (Dersom to kilder bare bekrefter *samme* verdi, er det ingen konflikt – da brukes bare den beste kilden.) Hver felttype i et infoboksskjema kan også stilles inn til enten å vise vinneren (standard), vise alle konkurrerende verdier med hver sin kilde, eller skjule feltet til konflikten er avklart.
4. **Artikkelens egen tekst har alltid siste ord:** Skriver en bidragsyter verdien inn lokalt i artikkelen, vises den uansett – og Wikidata-kilden droppes automatisk for det feltet.

---

## Full redaktørkontroll i hver artikkel

| Hva du vil gjøre i artikkelen | Hva du skriver i malen |
| :--- | :--- |
| Overstyre ett felt med egen tekst | `\|felt = ...` *(Wikidata-fotnote fjernes automatisk)* |
| Skjule ett felt helt | `\|felt = uten` *(eller `-`)* |
| Skjule fotnoten på utvalgte felt | `\|uten_ref = født, død` |
| Slå av automatiske fotnoter i hele boksen | `\|referanser = nei` |
| Kreve ekstern kilde på alle felt | `\|kun_kildebelagt = ja` |
| Slå av Wikidata-henting helt i én artikkel | `\|wikidata = nei` |
| Slå av automatiske kategorier fra infoboksen | `\|kategorier = nei` |
| Kombinere flere roller i én boks | `\|blokker = politiker, forfatter` |

---

## Enkelt å justere redaksjonell praksis underveis

Flere viktige redaksjonelle valg er lagt i sentrale innstillinger i stedet for å låses fast i malteksten, slik at fellesskapet enkelt kan justere praksis senere – på tvers av alle infobokser samtidig:

* **Datolenking:** Standard er ulenkede datoer (`22. juli 2011`) for å unngå tusenvis av rødlenker. Med én sentral innstilling kan vi når som helst bytte til å lenke spesifikke datoer som faktisk har egen artikkel (`[[22. juli 2011]]`), uten å lage rødlenker og uten å lenke besøksdatoer i referanselisten.
* **Automatiske kategorier:** Systemet har en generell kategorimotor som støtter alt fra biografier (fødsels-/dødsår, lærested, parti, stortingsverv) til geografi og arter/taksonomi – og som automatisk hopper over kategorier som ikke finnes på norsk Wikipedia (null rødlenker). Nye kategoriregler er skrudd **av** som standard og kan aktiveres én og én etter hvert som fellesskapet ønsker det.

---

## Dette ønsker vi tilbakemeldinger og konsensus om

1. **Overgang til én felles plattform for infobokser:** Er det støtte for å starte med de første pilotmalene bak eksisterende malnavn, med sikte på gradvis å samle øvrige infoboksfamilier (geografi, kultur, organisasjoner, biologi m.fl.) på samme motor?
2. **Håndtering av uenige kilder:** Er det en god løsning å la best kilde vinne ved uenighet på Wikidata og samtidig spore artiklene i en egen vedlikeholdskategori?
3. **Listebegrensning (`vis = 5`):** Er 5 synlige oppføringer før «og N til» en god standard for flerverdifelt?
4. **Kildekrav (`krev` på tall/vurderinger, `vis` på øvrige felt):** Er dette riktig balanse i startfasen, sammen med `|kun_kildebelagt = ja` og lokalt overstyringsvern?
5. **Datolenking og automatiske kategorier:** Skal vi starte med ulenkede datoer og dagens fødsels-/dødskategorier (med feilrettingene), og holde utvidet datolenking / nye kategoriregler som senere egne vedtak?

### Forslag til trygg, trinnvis innføring
* **Trinn 1 – Feilrettinger og måling på dagens maler:** Fikse `|qv=`-feilen og slå på sporing av ukjente parametre for å kartlegge hva artiklene faktisk bruker.
* **Trinn 2 – Konsensus og medvedlikeholdere:** Forankre reglene her på Torget / Tinget og få med 2–3 vedlikeholdere som ønsker oversikt over modulene.
* **Trinn 3 – Sandkassetesting mot ekte artikler:** Kjøre automatisk og visuell side-ved-side-sammenligning på 50–100 ekte artikler på tvers av sjangre (mål: feilfrie referanser, fungerende mørk/mobil-visning og infobokstid langt under 0,5 sekunder).
* **Trinn 4 – Gradvis overgang mal for mal:** Bytte ut bak eksisterende malnavn i pilotgruppene først, før vi utvider plattformen til flere infoboksfamilier.
