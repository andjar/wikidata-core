# Source history and attribution

The Datoside modules are adaptations of Norwegian Wikipedia contributors’ work under
[CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). Each source header links to its
original revision. Follow the page history for contributors. Adaptations use the shared WikidataKjerne
reader, date handling, selection and citations, with additional editorial controls.

* [Datoside](https://no.wikipedia.org/w/index.php?oldid=26097252) and submodules
  [typer](https://no.wikipedia.org/w/index.php?oldid=26097249),
  [person](https://no.wikipedia.org/w/index.php?oldid=26033140),
  [hendelse](https://no.wikipedia.org/w/index.php?oldid=26033142),
  [organisasjon](https://no.wikipedia.org/w/index.php?oldid=26033143),
  [annet](https://no.wikipedia.org/w/index.php?oldid=26033145) and
  [kvalifikator](https://no.wikipedia.org/w/index.php?oldid=26097250).
* [Template](https://no.wikipedia.org/w/index.php?oldid=26067055) and
  [query](https://no.wikipedia.org/w/index.php?oldid=26097246) with a configurable site.
  Date index samples retain just the rows from
  [Mal:Datoside/data](https://no.wikipedia.org/wiki/Spesial:Prefiksindeks/Mal:Datoside/data/),
  with ISO dates as subpage names.
* Earlier comparison copies in sports/original and tests/originaler correspond to
  [SportsResults](https://no.wikipedia.org/wiki/Spesial:Prefiksindeks/Modul:SportsResults/),
  [SportsUtilities](https://no.wikipedia.org/wiki/Modul:SportsUtilities) and
  [Ordførerliste](https://no.wikipedia.org/wiki/Modul:Ordførerliste).
  Keep their credit and check the original histories before redistribution.

Wikidata structured data is [CC0](https://www.wikidata.org/wiki/Wikidata:Licensing).
The reduced dates and swimming extracts preserve entity IDs and revision numbers.
They deliberately contain a subset of claims, participants and related items.
This inventory does not assign a new license to existing project files.

The reduced [Paris swimming](tests/data/swimming.json) fixtures use Wikidata structured data
([CC0](https://creativecommons.org/publicdomain/zero/1.0/)) from
[Q117156561](https://www.wikidata.org/wiki/Q117156561) and
[Q117156585](https://www.wikidata.org/wiki/Q117156585) and linked participants.
They cover selected results only.

[Collection samples](tests/data/collections.json) include reduced Wikidata claims for
[Oslo Opera House](https://www.wikidata.org/wiki/Q43280), [A Doll’s House](https://www.wikidata.org/wiki/Q669694),
[two](https://www.wikidata.org/wiki/Q50249887) [editions](https://www.wikidata.org/wiki/Q59994201)
and related items under CC0. Each item records its revision in `lastrevid`.
The [team sample](tests/data/lagperioder.json) contains the two Manchester United membership periods from [Cristiano Ronaldo on Wikidata, revision 2584254809](https://www.wikidata.org/w/index.php?title=Q11571&oldid=2584254809), reduced to the dates, reference and name under CC0.

The [read-only parameter inventory](reports/parameter-audit.json) records names and counts from
Norwegian Wikipedia. See the history of each listed article for contributors.
