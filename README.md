# Wikidata Core

A shared Wikidata toolkit for Wikipedia infoboxes, tables, date pages and running text. The pilot targets Norwegian Bokmål Wikipedia. **0.2.0a1** is intended for sandbox review.

| Start here | Guide |
|---|---|
| Make a template without Lua | [Norske oppskrifter](docs/oppskrifter.md) · [On-wiki help](wiki/Hjelp_Wikidataoppskrift.wikitext) |
| Show team membership, officeholders or works as a list | [Samlinger og tidsrom](docs/samlinger.md) |
| Create or check a candidate index | [Wikidataindeks v1](docs/indeksformat.md) · [Test plan](docs/pilot.md) |
| Try Listeria and Datoside or plan a migration | [Prøvedrift og tilbakeføring](docs/pilot.md) · [60-article inventory](reports/parameter-audit.json) |
| Extend the core or port it to another wiki | [Integration guide](docs/architecture.md) · [Norwegian maintainer guide](docs/vedlikeholderguide.md) |
| Review the release | [Changes](CHANGELOG.md) · [Source history and licensing](ATTRIBUTION.md) |

Templates can start with the current page, explicit IDs or a candidate list prepared by ListeriaBot. The same Lua selection code checks the underlying statements before a view formats them. **Wikidataindeks v1** is the only shared index format: `Datoside` uses per-day pages, while collections use undated class pages (`<PID>/klasse/<QID>`) or undated single-entity pages (`<PID>/<QID>`). Rebuild prototype indexes before switching. The Norwegian mayor mapping remains separate. Use `tools/sync_nowiki.py` for dry-run diffs and safe syncing to `no.wikipedia.org`. The sample queries still need an end-to-end trial with ListeriaBot.

## Quickstart

Use Python 3.11 or newer. Run these commands from the repository root.
The local harness uses Lua 5.1 through Lupa. You do not need a MediaWiki installation.

**Linux and macOS**

```sh
python3 -m venv .venv
source .venv/bin/activate
```

**Windows PowerShell**

```powershell
py -m venv .venv
.\.venv\Scripts\Activate.ps1
```

**Install dependencies and check the checkout** on either platform. The version
requirements are in [pyproject.toml](pyproject.toml).

```sh
python -m pip install "lupa>=2.2" "httpx>=0.27" "pytest>=8.0"
python -m pytest -q
python tools/generate_templatedata.py --check
python tools/compare_nowiki.py --offline-demo --out reports/offline.html
python tools/benchmark.py --runs 10
python tools/bundle.py --out reports/pilot.zip
```

The ZIP contains a manifest, separate wiki pages, installation notes and attribution. It performs no edits. The GitHub Actions workflow also builds it as `wikidata-core-pilot`.

Open `reports/offline.html` to inspect the Edvard Munch, Oslo and Fjellrev examples.
Try the mobile width, dark mode and Wikidata provenance controls. The offline
report uses fixed samples. It approximates rendering and cannot verify a live
MediaWiki installation.

## Try an infobox on a test page

After installing the modules and templates, try this on a page connected to a person.

```wikitext
{{Infoboks biografi
 | født = 12. desember 1863
 | bilde = uten
 | kun_kildebelagt = ja
}}
== Referanser ==
{{Referanser}}
```

The local birth date takes precedence. Remove that line to use Wikidata again.
`bilde = uten` hides the image. `kun_kildebelagt = ja` requests sourced statements.
Use `wikidata = nei` to turn off Wikidata for the box. For the demo bundle,
use `{{InfoboksV2 biografi}}` with the same parameters.

## Maintain and verify changes

* Edit the source under [wiki/](wiki/). For field definitions, inheritance,
  date rules and source policies, see the [Norwegian maintainer guide](docs/vedlikeholderguide.md).
  The [community proposal](docs/torget_forslag.md) is a draft for discussion.
* After changing schema parameters, run `python tools/generate_templatedata.py`.
  Run `python tools/recipes.py` to refresh the recipe templates.
  Review the generated changes in [wiki/Mal/](wiki/Mal/) and rerun the checks above.
* Run `python tools/export_nowiki_demo.py` to generate `export/InfoboksV2` (full set by default, with `manifest.json`, `Datoside` unprefixed, and `Infoboks` → `InfoboksV2`; pass `--mode demo` for the infobox-only subset) or download `wikidata-core-infoboks` from CI. Follow `OPPRETTINGSREKKEFOLGE.md` on an isolated wiki.
* Run `python tools/sync_nowiki.py` to preview planned edits and unified diffs against `no.wikipedia.org` (`--dry-run` default). Pass `--apply` with `NOWIKI_USER` and `NOWIKI_PASSWORD` (from `Spesial:Botpassord`) to sync; a hardcoded allowlist blocks live unprefixed `Infoboks` pages, and `baserevid` checks protect against remote conflicts.
* Run `python sports/sammenlign.py` to compare the table engine with the original
  modules on a saved snapshot. The [sports guide](sports/README.md) explains expected differences.

For an optional comparison using current Wikipedia and Wikidata API responses,
run the following with internet access. The report can change as articles and data change.

```sh
python tools/compare_nowiki.py --articles "Henrik Ibsen" "Edvard Munch" "Oslo" --out reports/live.html
```

## Repository Layout

* `wiki/Modul/WikidataKjerne.lua` & `wiki/Modul/WikidataKjerne/` — Shared Wikidata core.
  * Memoized `getBestStatements` / `getLabelWithLang` / `getSitelink` / `getReferencedEntityId` (`C.Px`/`L.xx`/`S` only; `getEntity` prohibited).
  * `dato.lua`: Precision-aware Norwegian dates, Julian/Gregorian conversion helpers, and age calculations using UTC from `os.date('!*t')`.
  * `navn.lua`: Historical place/institution names (`P1448` + `P580`/`P582`) with ambiguity detection and zero reference leakage.
  * `kilde.lua` selects eligible sources, validates HTTP(S) URLs (`erGyldigHttpUrl`, `urlEncodeId`), resolves `P1630` metadata (`hentEgenskapMetadata`), and builds reusable named references. `sitat.lua` formats the citation and its COinS metadata.
  * `utvalg.lua` & `formater.lua`: statement selection (rank, qualifier conditions, sources, conflicts, grouping and sorting) and an extensible formatter registry.
  * `tidsutvalg.lua`: date and period rules (`på_dato`, `overlapper`, `i_periode`, `hendelse_på`, `før`, `etter`, `siste_før`) with precision-aware boundaries and optional Julian matching for `Datoside`.
  * `samling.lua`, `dataside.lua` & `indeks.lua`: candidates from explicit Q-IDs and Wikidataindeks v1 pages, with per-row key counts. `radliste.lua` renders the same rows as a bulleted list or one row template per hit.
  * `kategori.lua`: opt-in category rules that only add categories with a local sitelink.
  * `snak.lua` & `definisjon.lua`: Shared snak/qualifier readers (also re-exported by the core), and definition loading for both engines: inheritance, key checking against a schema, template arguments and item selection.
  * `data/*.json`: Policy & UI `mw.loadJsonData` configuration only (`kildescore.json`, `i18n.json`, `sprak.json` including `julianskSkille`); all factual source metadata, formatter URLs (`P1630`), labels, and language names come dynamically from Wikidata and MediaWiki CLDR.
* `wiki/Modul/Infoboks/` — Single-`#invoke` `mw.html` infobox engine (`motor.lua`), accessible list collapsing (`liste.lua`), Codex-token dark-mode CSS (`styles.css`), shared field sets (`felles/filtre.lua`, `person.lua`, `sted.lua`), coordinates and Kartographer maps (`felles/kart.lua`), and pilot schemas (`biografi.lua`, `forfatter.lua`, `person_med_verv.lua`, `norsk_kommune.lua`).
* `wiki/Modul/Wikidatatekst.lua` & `wiki/Modul/Befolkning.lua` — Unified inline prose, population, and standalone citations (`{{Wikidatatekst}}`, `{{Befolkning}}`, `{{Wikidata-kilde}}`). `Befolkning.lua` is a thin backward-compatible shim delegating to `Wikidatatekst.lua`.
* `wiki/Modul/Rodliste_Wikidata.lua` — Norwegian Red List stopgap.
* `wiki/Modul/Etterfolgerboks.lua` — Succession boxes (`{{Etterfølgerboks}}`) built from `P39` + `P1365`/`P1366` with contiguous-term merging and `|merknader=`.
* `wiki/Modul/Wikidatalenker.lua` & `Wikidatalenker/data.json` — Grouped Norwegian/international external links (`{{Wikidatalenker}}`) reusing `kilde.hentEgenskapMetadata`.
* `wiki/Modul/WikidataOppskrift.lua` — Named fields and template recipes.
* `wiki/Modul/Datoside.lua` and `Datoside/` — Daily events backed by saved Listeria candidates, plus `kalender.lua` & `kalender.json` (1700-03-01 Julian/Gregorian cutoff for `nb`/`nn`, computus, Norwegian holidays, Primstaven, ISO week from 1973, transition-era `(jul.)`/`(greg.)` tagging).
* `wiki/Modul/Medaljer.lua` — Podiums, delegation lists and standings.
* `wiki/Mal/*.wikitext` — Template wrappers, documentation and Listeria examples.
* `wiki/Modul/Tabell/` & `sports/` — Declarative Wikidata table engine (`motor.lua`, shared dark-mode-safe `styles.css`, universal `|merknader=`, generalized `embete.lua`, domain formatters in `format/`) with athletics result definitions, a real Wikidata snapshot and side-by-side comparison against the original `Modul:SportsResults/*` modules (see `sports/README.md`).
* `harness/` — Offline Lua 5.1 (`lupa`) Scribunto runtime, Wikibase aspect telemetry, and `Extension:Cite` (`<ref>` / `<references />`) simulator.
* `tools/` — `generate_templatedata.py`, `recipes.py`, `export_nowiki_demo.py`, `sync_nowiki.py`, `bundle.py`, `benchmark.py`, and `compare_nowiki.py`.
* `docs/` — Community RFC (`torget_forslag.md`), integration guide (`architecture.md`), index/collection/recipe guides, and 3-tier maintainer guide (`vedlikeholderguide.md`).
