# Norwegian Wikipedia Infobox & Wikidata Reference Architecture

A modular, Parsoid-ready Lua engine (`Modul:WikidataKjerne/*` + `Modul:Infoboks/*`), TemplateStyles sheet, and offline Scribunto + `Extension:Cite` test suite designed for Norwegian Bokmål Wikipedia (`no.wikipedia.org`).

## Repository Layout

* `wiki/Modul/WikidataKjerne.lua` & `wiki/Modul/WikidataKjerne/` — Shared 4-layer Wikidata core:
  * Memoized `getBestStatements` / `getLabelWithLang` / `getSitelink` / `getReferencedEntityId` (`C.Px`/`L.xx`/`S` only; `getEntity` prohibited).
  * `dato.lua`: Precision-aware Norwegian dates and `mw.date` age/staleness calculation.
  * `navn.lua`: Historical place/institution names (`P1448` + `P580`/`P582`) with ambiguity detection and zero reference leakage.
  * `kilde.lua`: Anti-circularity filter, quality scorer, dynamic `P1630`/`P9073`/`P248` 4-tier pure-Lua CS1 + Zotero COinS synthesizer, per-context `P813` canonicalizer, and deterministic `wd-<hash>` `<ref>` deduplication.
  * `utvalg.lua` & `formater.lua`: 5-step declarative statement filter and extensible formatter registry.
  * `snak.lua` & `definisjon.lua`: Shared snak/qualifier readers (also re-exported by the core), and definition loading for both engines: inheritance, key checking against a schema, template arguments and item selection.
  * `data/*.json`: Policy & UI `mw.loadJsonData` configuration only (`kildescore.json`, `i18n.json`); all factual source metadata, formatter URLs (`P1630`), labels, and language names come dynamically from Wikidata and MediaWiki CLDR.
* `wiki/Modul/Infoboks/` — Single-`#invoke` `mw.html` infobox engine (`motor.lua`), accessible list collapsing (`liste.lua`), Codex-token dark-mode CSS (`styles.css`), shared field sets (`felles/filtre.lua`, `person.lua`, `sted.lua`), and pilot schemas (`biografi.lua`, `forfatter.lua`, `person_med_verv.lua`, `norsk_kommune.lua`).
* `wiki/Modul/Befolkning.lua` & `wiki/Modul/Rodliste_Wikidata.lua` — Synchronized inline prose wrappers (`{{Befolkning}}`, `{{Wikidata-kilde}}`) and Norwegian Red List stopgap.
* `wiki/Mal/*.wikitext` — One-line `#invoke` templates with synced static `<templatedata>` JSON.
* `wiki/Modul/Tabell/` & `sports/` — Declarative Wikidata table engine (`motor.lua`, domain formatters in `format/`) with athletics result definitions, a real Wikidata snapshot and side-by-side comparison against the original `Modul:SportsResults/*` modules (see `sports/README.md`).
* `harness/` — Offline Lua 5.1 (`lupa`) Scribunto runtime, Wikibase aspect telemetry, and `Extension:Cite` (`<ref>` / `<references />`) simulator.
* `tools/` — `generate_templatedata.py` and `compare_nowiki.py` (live MediaWiki/Wikidata side-by-side HTML comparison generator).
* `docs/` — Community RFC (`torget_forslag.md`) and 3-tier maintainer guide (`vedlikeholderguide.md`).

## Quickstart

```powershell
.venv\Scripts\pytest -v
.venv\Scripts\python tools/generate_templatedata.py --check
.venv\Scripts\python tools/compare_nowiki.py --articles "Henrik Ibsen" "Edvard Munch" "Jens Stoltenberg" "Oslo" "Fjellrev" --out reports/comparison.html
```
