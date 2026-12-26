# Declarative Wikidata tables (`Modul:Tabell/*`)

`Modul:Tabell/motor` does for tables what `Modul:Infoboks/motor` does for infoboxes: a table is a small
definition module that names the rows and columns, and the engine does fetching, sorting, formatting,
escaping and references on top of `Modul:WikidataKjerne`. The first users are the athletics result tables
that `Modul:SportsResults/*` + `Modul:SportsUtilities` make today.

## Files

| Wiki page | File | Replaces |
|---|---|---|
| `Modul:Tabell/motor` | `wiki/Modul/Tabell/motor.lua` | generic parts of `SportsUtilities` |
| `Modul:Tabell/styles.css` | `wiki/Modul/Tabell/styles.css` | shared dark-mode-safe CSS for tables, medals, and succession boxes |
| `Modul:Tabell/format/sport` | `wiki/Modul/Tabell/format/sport.lua` | formatting parts of `SportsUtilities` (medals, flags, times, lengths, badges, `poeng`, `vind`) |
| `Modul:Tabell/løp` | `wiki/Modul/Tabell/lop.lua` | `SportsResults/IndividueltLøp` |
| `Modul:Tabell/stafett` | `wiki/Modul/Tabell/stafett.lua` | `SportsResults/Lagstafett` |
| `Modul:Tabell/teknisk` | `wiki/Modul/Tabell/teknisk.lua` | `SportsResults/Lengde` |
| `Modul:Tabell/heat` | `wiki/Modul/Tabell/heat.lua` | shared base for the two below |
| `Modul:Tabell/semifinaler` | `wiki/Modul/Tabell/semifinaler.lua` | `SportsResults/Semifinals/IndividueltLøp` |
| `Modul:Tabell/innledende_heat` | `wiki/Modul/Tabell/innledende_heat.lua` | `SportsResults/Rounds/IndividueltLøp` |

File names are ASCII (`lop.lua` is `Modul:Tabell/løp`); the harness maps them the same way as before.

Use on the wiki: `{{#invoke:Tabell/motor|vis|løp}}` (the page's own item), `…|vis|løp|qid=Q140885764`,
or from a template where the first positional parameter is the item, as with the old modules.
`{{#invoke:Tabell/motor|dok|teknisk}}` prints a table that documents a definition, for its /doc page.

## What a definition looks like

```lua
return {
	formater = 'sport',                         -- domain formatters: Modul:Tabell/format/sport
	rader = { egenskap = 'P710' },              -- one row per participant statement (via utvalg)
	sorter = 'plass',                           -- by that column's qualifier: numeric, empty last, stable
	radstil = { format = 'medaljefarge', kolonne = 'plass' },
	kolonner = {
		{ id = 'plass', overskrift = '#', verdi = { kvalifikator = 'P1352' }, format = 'plassering',
		  reserve = { verdi = { kvalifikator = 'P793', velg = 'første treff' }, format = 'merke', tekst = '–' } },
		{ id = 'utøver', overskrift = 'Utøver', verdi = { hoved = true }, format = 'lenke' },
		{ id = 'forsøk', overskrift = '$1', verdi = { kvalifikator = 'P2043' }, format = 'lengde', tom = '–',
		  dynamisk = { deler = { egenskap = 'P527', etikett = '[Aa]ttempt #(%d+)' } } },
		{ id = 'merknad', overskrift = 'Merknad', verdi = { kvalifikator = 'P1552', velg = 'alle' },
		  format = 'merke', skille = ' ', kilder = true },
	},
}
```

Variants inherit: `semifinaler.lua` is `{ arver = 'heat', deltabeller = { klasse = 'Q599999' } }`.
Adding a column, renaming a header or moving the notes column is a one-line edit in a definition, and
a new event type (say, high jump with heights as parts) is a new definition, not a new module.
The full list of keys is at the top of `motor.lua`.

Definitions are checked when they load. A misspelt key (`kvalifkator`), an unknown value
(`velg = 'noen'`), an unknown format name or a `sorter`/`radstil` column that doesn't exist gives a
preview warning on every page that uses the table and is listed at the top of
`{{#invoke:Tabell/motor|dok|<navn>}}`. `tests/test_kjerne_fleksibilitet.py` checks that all shipped
definitions (and infobox schemas) are free of such errors.

## How it sits on the core

The engine is mostly glue. Everything Wikidata-specific comes from `Modul:WikidataKjerne`:

| Engine step | Core piece |
|---|---|
| load definition, `arver`, key checking, `qid=`/positional item | `WikidataKjerne/definisjon` (shared with the infobox engine) |
| rows and sorting | `WikidataKjerne/utvalg` (`rang = 'beste'`, `sorter = { kvalifikator, tall }`) |
| reading qualifiers | `kjerne.kvalifikatorer`, `snakId`, `snakTall`, … (`WikidataKjerne/snak`) |
| formatting values | `WikidataKjerne/formater` (`formaterSnak`; `tall`, `varighet`, `mengde`, `lenke`, `tekst` …) |
| sport-only formats | `Tabell/format/sport`, passed as `opt.formatere` (same signature as core formatters) |
| class filter for heats | `kjerne.sjekkInstansAv` |
| references | `WikidataKjerne/kilde` |

## Checked against the current modules

`sports/data/em2026_compact.json` is a snapshot of the Wikidata items behind three real pages
(EM i friidrett 2026: 100 m menn, 4 × 400 m stafett blandet, kulestøt menn; 235 items), and
`sports/original/` holds byte-identical copies of the live modules. `python3 sports/sammenlign.py`
runs old and new on the same data and compares every cell; `tests/test_tabell_sport.py` makes that a test.
All cells are the same except these deliberate changes:

* **Kulestøt shows 6 attempt columns, not 10.** The old module made one column per `P527` part, so the two
  qualification groups and two combined groups became columns 7–10 with qualification marks in them. The
  definition only takes parts whose label is `Attempt #N`.
* **No `mw.wikibase.getEntity`.** The old modules load every athlete and part as a whole entity (expensive
  function, "X" usage on all of them). The new tables use the same `getBestStatements` path as the infoboxes.
  Heat tables pick their parts with the core's class check (`sjekkInstansAv`), which also accepts subclasses
  of semi-final/heat; the test harness counts a couple more items for that than for the old direct P31 read.
* **Text from Wikidata is escaped**, and the whole output is no longer run through `frame:preprocess`, so a
  label cannot inject templates or categories. Badge tooltips are attribute-escaped.
* **Labels in a fallback language get `<span lang="…">`**, and a linked athlete shows the Norwegian
  article title rather than an English label (Khristo/Hristo Iliev): both are the core's normal rules.
* **References** come from `Modul:WikidataKjerne/kilde` (scored, deduplicated, Wikipedia filtered out).
  Default is the best one per statement; `kilder = { maks = 2 }` gives more.
* Norway’s relay result now displays **CR** for the European Athletics Championships record
  (`P1552 = Q141102600`) alongside the national record and European lead.
* Heat titles escape `'` as `&#39;` (renders the same).

Kept on purpose for parity: the Netherlands flag comes from Q55's deprecated `P297` "NL", like before
(read with `hentAlleUtsagn(…, { medForeldet = true })`, only to pick the flag template).

## Medal tables

`Modul:Medaljer` reads an edition’s P527 events and shares `Modul:Tabell/styles.css` (dark-mode-safe `wd-rad-gull`, `wd-rad-solv`, `wd-rad-bronse` classes). Use `oversikt` for the podium per event,
`statistikk` for medal counts (with Norwegian label tie-breaking) or `liste` on a delegation with one P1344 edition.
Explicit supported P166 medals are the default. Enable `bruk_plassering=ja` only for a verified finals-only dataset.
`Modul:Tabell/format/sport` also exposes `poeng`, `vind`, and `nullstillCache()`.
The regression sample covers three events, including a mixed relay. See [tests](../tests/test_medals.py).
