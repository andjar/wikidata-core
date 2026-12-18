# Release notes

## Unreleased

* Share candidate and statement selection across infoboxes, prose, tables, lists and date pages. Keep sources with their original statements and support single-statement exclusions in collection recipes.
* Correct interval selection when the start and end have different precision. Reject contradictory dates and retain historical statements of normal rank for dated queries.
* Add opt-in [Wikidataindeks v1](docs/indeksformat.md), four example queries and maintenance categories. Legacy indexes now need an explicit zero count when the list is empty.
* Update the isolated InfoboksV2 export, editor help and [pilot checklist](docs/pilot.md). A live ListeriaBot trial is still pending.

## 0.2.0a1 · pilot

* Unified narrow Wikibase access, date-based selection, quantity and time comparison, statement provenance and per-subject citation titles. Population totals exclude P518 parts even when no total exists. Strict sourcing also applies to images, secondary lookups and fields with hidden footnotes.
* Added a shared index reader, an attributed Datoside adaptation, explicit event suppression, combined references, Gregorian date checks, optional week display and publication locations. The existing date and mayor row formats remain supported.
* Added wikitext recipes, static TemplateData, JSON examples, field explanations, inline prose, building and book infoboxes, indexed lists, swimming tables and medal summaries.
* Added an opt-in migration wrapper, a 60-article parameter inventory, localized core profiles, a benchmark, CI checks and a review archive. Read [the pilot checklist](docs/pilot.md) before any wiki rollout.

The compact index is experimental. Existing Wikipedia installations, community decisions and bot schedules are unchanged by this repository release.
