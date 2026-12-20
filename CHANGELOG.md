# Release notes

## Unreleased

* One data page can hold every office of a class, like `Mal:Ordførerliste/data` does for mayors. The new query [`Mal:Wikidataindeks/v1/P39/klasse/<klasse>`](wiki/Mal/Wikidataindeks_v1_P39_klasse.wikitext) writes one undated row per office with all holders. Collection tables without `data=` try the page for the exact date or period first, then the class page for each P31 value of the group (at most three). Recipes can opt in to `valgfri_tid=ja` (`rader.tidValgfri`) so the article may leave the dates out and show all periods; `Innehavere av verv` does this.
* The mayor list reads the same shared page: it finds the municipality's office through P1313 and gives the same table as with `Mal:Ordførerliste/data`. Without `data=` it uses the shared page once it exists, otherwise the old one. A split index (`data=A,B`) now only needs each group on one of the pages.
* Share candidate and statement selection across infoboxes, prose, tables, lists and date pages. Keep sources with their original statements and support single-statement exclusions in collection recipes.
* Correct interval selection when the start and end have different precision. Reject contradictory dates and retain historical statements of normal rank for dated queries.
* Select the same statement for a named field and its equivalent raw property specification. Keep the best eligible citation when several claims identify the same work. Warn when an infobox would ignore a numbered parameter.
* Use [Wikidataindeks v1](docs/indeksformat.md) for date pages and collections. All six queries automatically count distinct keys per group in `antall`, including zero for empty results. Editors never set it in an article. Refresh the queries and regenerate any two-count prototype rows before switching. The Norwegian mayor mapping stays in the office module.
* Use explicit exclusions for date events. Review manual entries for duplicates. Collection presets now accept the same additions, exclusions and page overrides.
* Retire the forwarding medal modules, `datakilde`, `dataside.les`, `samling.kandidater`, `formater.hentRegistry` and `templatedataJson`. Use `Medaljer`, `data`, `dataside.hent`, `samling.finn` and `visning=templatedata` where applicable.
* One switch, `vedlikehold` under `automatiskeKategorier` in `i18n.json`, turns all maintenance categories on or off together (infoboxes, tables, date pages, population figures, red-list status). Content categories are not affected. The shared names for index errors, outdated indexes and mayor lists moved from Lua into `i18n.json`.
* Office blocks are easier to skim: each office has a clearly tinted heading with a rule above it, its rows sit on a lighter background, and each term line is a small sub-heading. The section heading is darker than the office headings. Rows get the classes `ib-verv-del` and `ib-verv-flere`, styled in light and dark mode.
* Offices in biographies: one heading per position (with the organisation from P2389), all terms under it with cabinet (P5054), role (P2868) and dates as precise as Wikidata has them. Back-to-back terms with the same constituency and group are merged. Positions beyond `maksVerv` (now 8) go into a collapsed list instead of being dropped, so a former prime minister no longer loses that office behind five newer ones.
* Biographies show siblings (P3373), the year of an academic degree and membership periods. Alt text no longer repeats the visible caption, and signatures get «Navns signatur».
* Recipes and table definitions can opt in to `åpen_slutt=ja`: an end date of *no value* then counts as an ongoing period up to today. Missing or unknown end dates stay unresolved.
* Infoboxes can show coordinates and a Kartographer map (`kart` in the schema, `felt=kart` in recipes). The municipality box now reads `koordinater`, `lat`, `long`, `kart`, `karttekst` and `zoom` instead of ignoring them. Images from Wikidata get alt text from their caption (P2096) or the item label.
* Biographies show the age at death when the article gives a plain local death date.
* `siste_før` now uses measurements with year or month precision when they are certainly the latest. One old, coarse value no longer hides a newer exact one. Overlapping or undated candidates still leave the element out with a warning.
* Read index rows whatever the case of the first letter or a `Mal:` prefix on the row template, as MediaWiki does. Old row formats are still rejected.
* `Wikidatatekst` joins several values as a Norwegian list («A, B og C»). Building lists sort by name. Millennium precision is shown as «2. årtusen», and a local «1850-årene» is read as a decade. Infobox tracking categories have a fixed order.
* Separate citation style from scoring. Generate the demo and pilot archives from the same sources. A live ListeriaBot trial is still pending.

## 0.2.0a1 · pilot

* Unified narrow Wikibase access, date-based selection, quantity and time comparison, statement provenance and per-subject citation titles. Population totals exclude P518 parts even when no total exists. Strict sourcing also applies to images, secondary lookups and fields with hidden footnotes.
* Added a shared index reader, an attributed Datoside adaptation, explicit event suppression, combined references, Gregorian date checks, optional week display and publication locations. The existing date and mayor row formats remain supported.
* Added wikitext recipes, static TemplateData, JSON examples, field explanations, inline prose, building and book infoboxes, indexed lists, swimming tables and medal summaries.
* Added an opt-in migration wrapper, a 60-article parameter inventory, localized core profiles, a benchmark, CI checks and a review archive. Read [the pilot checklist](docs/pilot.md) before any wiki rollout.

The compact index is experimental. Existing Wikipedia installations, community decisions and bot schedules are unchanged by this repository release.
