# Integration guide · 0.2.0a1

The public Lua facade is `Modul:WikidataKjerne`. Existing entry points still use Norwegian names. Keep them stable while localizing template names, parameters and messages. [Editor recipes](oppskrifter.md) and the [pilot checklist](pilot.md) are in Norwegian.

## Three steps shared by the views

| Step | Interface | Responsibility |
| --- | --- | --- |
| A · Find candidates | `definisjon.finnKandidat`, `samling.finn`, `dataside.hent` | Resolve an explicit or page ID, combine manual IDs with an index, or read date groups. Each candidate has `element` and may carry a path (`sti`) and group context. |
| B · Select statements | `utvalg.treff(candidate, spec, options)` | Return facts and an unresolved count. Each fact carries the original statement, its subject and property, the value and, when relevant, a matching date, group or conflict flag. Use `utvalg.fakta` for detailed diagnostics. Retain separate statements for repeat appointments. |
| C · Present | Infoboks, Wikidatatekst, Tabell, `WikidataKjerne/radliste`, Datoside, Etterfølgerboks, Wikidatalenker | Choose the layout, wording, row template and event sections. Delay footnotes until the view knows which facts will appear. |

For example, the author of *A Doll’s House* can be retrieved from the work’s page, an explicit ID, a manual list or a reverse P50 index. [The integration test](../tests/test_flyt.py) traces the same statement ID through all four paths. Use [the v1 guide](indeksformat.md) to build an index. SPARQL stays on the data page and runs outside the article parse.

## From statement to reader

1. `WikidataKjerne/oppslag` owns the narrow Wikibase calls and per-parse caches. `snak` reads raw values, units and qualifiers without fetching data. Use `hentAlleUtsagn` when dates or filters require all non-deprecated statements. `hentBesteUtsagn` respects Wikibase best rank. The exceptional `medForeldet` option is for diagnostics or technical keys.
2. `egenskaper.felt(name)` returns a fresh field definition (including optional `hvor` conditions). `utvalg.utvalg(qid, spec)` applies eligibility, source policy, grouping, ranking and sorting. It returns ordered groups with the selected original statements and a conflict flag. `utvalg.fakta(qid, pid, st, datePid, evaluate)` retains the subject, property, statement, raw value, qualifying date, precision, source status and origin. Evaluating sources is optional. `ikke_vurdert` means no check was requested.
3. `formater.formaterSnak` and `formaterUtsagn` return text and optional ordering keys. Escape Wikidata strings at the output boundary. Preserve the original statement until `kilde.lagRefTagger` can use the real subject and property. For merged events, supply each contributing statement. Do not emit references for discarded rows.
4. Infoboks handles local overrides, media, layout and categories. `Infoboks/felles/kart` adds a coordinate row and a Kartographer map from P625 when a schema sets `kart`; images from Wikidata get the item label as alt text, since the caption is already visible. Offices (P39) are grouped per position and organisation, back-to-back terms are merged, and positions beyond `maksVerv` move to a collapsed list instead of being dropped. Tabell owns cells, sorting, universal multiline `|merknader=` (statement ID, `QID (YYYY)`, `QID`, timeline year/range, auto-hiding `Merknad` column), and shared dark-mode CSS (`Modul:Tabell/styles.css`). `Tabell/embete` generalizes officeholder tables beyond Norwegian mayors. `Wikidatatekst` exposes named fields (`vis`), population (`befolkning`), and standalone citations (`kilde`) to prose; `Modul:Befolkning` is a thin compatibility shim. `Etterfølgerboks` renders `P39` + `P1365`/`P1366` succession boxes. `Wikidatalenker` renders grouped external links using `kilde.hentEgenskapMetadata`. Datoside handles event semantics and calendar logic. Medaljer aggregates event results before rendering. All views use the common access and citation modules.
5. `kun_kildebelagt=ja` applies independently of footnote visibility. Local values remain editorial input. Labels, sitelinks and technical routing keys do not establish that a claim has a source. Source scoring is a heuristic. It cannot establish that a source is reliable or actually supports a claim.

## Adding a template

Prefer `WikidataOppskrift` for an existing row type. Template settings are read from the invoke frame and article values from the parent. A numbered list replaces the defaults. Put a new reusable PID, format and selection rule in `egenskaper`. A new row source belongs in a domain module when the data shape changes. Never interpolate article parameters into module names or SPARQL.

For structured definitions, use `{{#invoke:Infoboks/motor|vis|bygning.json}}` or `{{#invoke:Tabell/motor|vis|svomming.json}}`. These are independent minimal examples. The loader copies JSON before applying the same inheritance and validation rules used by the Lua definitions. The infobox permits one inheritance level. The table example inherits `løp`. Use `dok` to review warnings and inspect the real output before publishing. JSON cannot supply executable formatters.

## Candidate indexes

`dataside.hent(pages, options)` accepts a title or list of titles and returns `elementer`, `orden`, `sider` and `utdatert`. Each page records scope, emptiness and expiry. Pass `type=hendelser` and the ISO date for events. For `type=relasjon` pass the target group, property and any time rule and dates. A restricted index must match the requested scope. A broader undated index can supply a narrower query.

Only `Wikidataindeks/v1` rows are accepted. `indeks.nokkel` parses `Qn@Pn` or an event path `Qn@Pn:Pn` once. Each query computes `antall` from `COUNT(DISTINCT ?par)` per group. ListeriaBot writes it alongside the list on each refresh. Article templates never supply this value. Lua rejects duplicate keys and checks the count against the complete keys in the same row. A single item may contribute several keys. An empty result requires `antall=0`. A failed part returns `nil, reason` and stops the read. An expired page warns and remains usable. Bare Q-IDs are allowed in `elementer`. The Norwegian mayor mapping lives in `Tabell/format/embete` because one municipality may map to several office IDs.

`Tabell/format/samling` supplies the default page for each supported query, checking undated class pages (`Mal:Wikidataindeks/v1/<pid>/klasse/<klasse>`) first and undated single-entity pages (`Mal:Wikidataindeks/v1/<pid>/<gruppe>`) second. Dated relation index pages (`/from/to` and `/YYYY-MM-DD`) are no longer used; per-day index pages are kept only for `Datoside`. For a different search, specify `elementer` or `data`. Check graph coverage and query filters. For example, an index of works omitting editions cannot serve a generic P50 list that needs both. A correct count cannot detect that omission.

### Composing date-page sentences

Dates accept positive years 1–9999 and day precision or better. `Datoside/kalender.lua` and `kalender.json` handle the locale's Julian/Gregorian cutoff (`julianskSkille` in `data/sprak.json`: `1700-03-01` for `nb`/`nn`, `1582-10-15` for `en`), exact transition-year day counts (rejecting skipped days such as 19–28 February 1700), Julian and Gregorian Easter computus, historical pre-1770 holidays, fixed Norwegian holidays, Primstaven *merkedager*, and default ISO week numbers from 1973. The date index query fetches both Gregorian (`Q1985727`) and Julian (`Q1985786`) dates; in the transition era (1582–1918), statements using the opposite calendar are tagged `(jul.)` or `(greg.)`. Missing calendar metadata is treated as Gregorian for older extracts. Review each matching statement, including multiple appointments with the same start date. Suppress an item, path or statement explicitly. Linking an article in local prose no longer hides an event.

`Datoside/kvalifikator` combines selected events in step C. For “X replaced Y as Z”, an incoming P39 statement with P580 may name Y directly via P1365. A matching P39 departure with P582 for the same office can also identify X via P1366. If both events support the sentence, retain both statements for citations. A shared date and office alone leave the events separate. `Datoside/annet` adds creator attribution (`P50`/`P57`/`P175`) for `verk` items. Edit the wording, class mappings and optional `aviser` link in `Datoside/typer`. Localize citation markup in `WikidataKjerne/sitat` independently of the source rules in `WikidataKjerne/kilde`.

### Medal summaries

The medal modules accept the general and Olympic gold, silver and bronze P166 values mapped in `Medaljer.lua`. The optional placement fallback needs verified final events. One team earns one award, ties keep every winner, and missing P1268 prevents assignment to a delegation. Only direct edition parts are scanned. Check record codes, classes, mixed-team representation and local templates before extending to another competition.

### Collections and time

`WikidataKjerne/samling.finn` combines group-scoped index entries with optional candidate IDs and exclusions. It returns candidates, an error slot and optional index metadata. `samling.rader` keeps the original subject, property and statement together while filtering periods and sorting across subjects. `WikidataKjerne/tidsutvalg` checks whether the dates prove a match, rule it out or leave it unresolved. It treats approximate boundaries as ranges and omits unresolved matches with a warning from the table engine. `siste_før` compares the possible days of all dated measurements: a year- or month-precision value is used when it is certainly the latest, and the element is left out only when two candidates could overlap or one has no readable date. A point-in-time query needs both preferred and normal statements. A dated index cannot serve as a complete history.

`Tabell/motor` builds cells and tables. `WikidataKjerne/radliste.vis` reuses the cell formatter for lists. `WikidataOppskrift.forHver` can pass formatted columns to a row template named in the recipe. For historical queries, use qualifiers on the selected statement for changing attributes. The recipe blocks unrelated present-day lookups. A team membership alone cannot attest tournament selection. See [worked examples in Norwegian](samlinger.md).

## Porting

* Edit `data/sprak.json` to configure language priority, `julianskSkille` (Julian/Gregorian cutoff date), day punctuation, decade, century and millennium patterns, era and file namespace. The content language supplies number and month formatting, and Wikibase supplies the local sitelink. Tests exercise selected nb, nn and en behavior. Other languages need a profile.
* Translate `data/i18n.json`, the field registry, `Datoside/kalender.json` (fixed holidays and Primstaven *merkedager*), `Wikidatalenker/data.json` (grouped external links), and template documentation. Row labels such as «Født» and «Død» in `Infoboks/felles/person`, most warnings and the language map used in citations (`SPRAAK_KODER` in `WikidataKjerne/kilde`) are still hard-coded in Lua. Review Norwegian local date parsing, category names, links, template calls, sports badges, Datoside prose, navigation, maps and newspaper links. `WikidataKjerne/rodliste` contains Norwegian red-list presentation. A locale profile alone does not translate these features.
* Review `data/kildescore.json`, living-person policy (`blpKrevKilde` stays off in `Infoboks/biografi.lua` until community consensus), date linking and statement exclusions with the target community. Check the namespace alias for `Modul:` and `Mal:`, bot templates, page names and the sitelink host in the date query. Rehearse on an isolated wiki.
* Run the checks in README. The offline benchmark measures first and repeated invocations in the same Lua runtime, with per-invoke caches reset. Each new pair starts with a fresh store. Timings exclude creating the Python harness. Counts and timings are diagnostic, and live parser limits must be checked separately.

### Reading the Datoside benchmark

The captured index for 14 October 2021 contains 194 distinct candidates. The small April 1940 entity fixture contains none of them, so the sparse case measures index processing and missing lookups. The synthetic case supplies 194 matching birth statements with distinct labels and URL references. A regression test checks that all 194 people and citations reach the output. Neither case estimates the real mix of events or live wiki latency.

## Known limitations

These are deliberate choices in 0.2.0a1 or gaps that a wiki should weigh before adopting the toolkit.

* **Open periods.** Time rules need both a start and an end on the statement. A recipe can opt in with `åpen_slutt=ja` (`rader.aapenSlutt = true` in a table definition): an end date set to *no value* then counts as ongoing up to today. A missing P582 or *unknown value* stays unresolved, and a future date cannot be proven. The sample queries for teams and offices still require an end date; [the index guide](indeksformat.md#hva-kan-falle-utenfor-søket) has an untested variant.
* **Calendars.** `Datoside` supports both Julian (`Q1985786`) and Gregorian (`Q1985727`) dates according to `julianskSkille` in `data/sprak.json`, tagging mismatched dates in the 1582–1918 transition era with `(jul.)`/`(greg.)`. Collection period rules in `tidsutvalg.lua` still treat Julian dates as unresolved.
* **Shared budgets.** Datoside (`maksKlasseoppslag`) and the building collection (50 class lookups per table) each have their own limit. Several templates on one page can still exceed the parser's expensive-function count. There is no page-wide budget in `oppslag`.
* **Harness fidelity.** All checks run against the Lupa harness, not a real MediaWiki. Differences in Scribunto, Cite, Kartographer or TemplateStyles are only caught in the sandbox rehearsal described in the pilot checklist.
