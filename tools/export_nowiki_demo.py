"""Export ready-to-paste MediaWiki modules, templates, and demo wikitext for no.wikipedia.org."""

from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path

if __package__:
    from .bundle import ROOT, WIKI, source_pages
else:
    from bundle import ROOT, WIKI, source_pages


# Dependencies first. Page titles and content models come from the pilot manifest.
DEMO_MODULES = (
    "WikidataKjerne/data/i18n.json",
    "WikidataKjerne/data/kildescore.json",
    "WikidataKjerne/data/sprak.json",
    "WikidataKjerne/oppslag.lua",
    "WikidataKjerne/egenskaper.lua",
    "WikidataKjerne/sprak.lua",
    "WikidataKjerne/snak.lua",
    "WikidataKjerne.lua",
    "WikidataKjerne/dato.lua",
    "WikidataKjerne/navn.lua",
    "WikidataKjerne/sitat.lua",
    "WikidataKjerne/kilde.lua",
    "WikidataKjerne/tidsutvalg.lua",
    "WikidataKjerne/utvalg.lua",
    "WikidataKjerne/rodliste.lua",
    "WikidataKjerne/formater.lua",
    "WikidataKjerne/kategori.lua",
    "WikidataKjerne/definisjon.lua",
    "Infoboks/styles.css",
    "Infoboks/liste.lua",
    "Infoboks/felles/filtre.lua",
    "Infoboks/felles/person.lua",
    "Infoboks/felles/sted.lua",
    "Infoboks/felles/kart.lua",
    "Infoboks/biografi.lua",
    "Infoboks/motor.lua",
    "Infoboks/forfatter.lua",
    "Infoboks/person_med_verv.lua",
    "Infoboks/norsk_kommune.lua",
    "Wikidatatekst.lua",
    "Befolkning.lua",
    "Rodliste_Wikidata.lua",
)


def _rewrite_for_prefix_map(text: str, prefix_map: dict[str, str]) -> str:
    """Rewrite module and template references cleanly according to prefix_map.

    Datoside is intentionally never prefixed unless explicitly included in prefix_map.
    """
    for old, new in prefix_map.items():
        if not old or old == new:
            continue
        # Modul:<Old>/* references
        text = text.replace(f"'Modul:{old}/", f"'Modul:{new}/")
        text = text.replace(f'"Modul:{old}/', f'"Modul:{new}/')
        text = text.replace(f"-- Modul:{old}/", f"-- Modul:{new}/")
        text = text.replace(f"/* Modul:{old}/", f"/* Modul:{new}/")
        text = text.replace(f"Modul:{old}/", f"Modul:{new}/")
        text = text.replace(f"{{{{#invoke:{old}/", f"{{{{#invoke:{new}/")
        # Standalone Modul:<Old> references (avoid partial prefix match)
        for quote in ("'", '"'):
            text = text.replace(f"{quote}Modul:{old}{quote}", f"{quote}Modul:{new}{quote}")
        text = text.replace(f"{{{{#invoke:{old}|", f"{{{{#invoke:{new}|")
        # Template references Mal:<Old> ... (e.g. Mal:Infoboks biografi -> Mal:InfoboksV2 biografi)
        text = text.replace(f"Mal:{old} ", f"Mal:{new} ")
        text = text.replace(f"Mal:{old}/", f"Mal:{new}/")
        text = text.replace(f"malNavn = '{old} ", f"malNavn = '{new} ")
        text = text.replace(f'malNavn = "{old} ', f'malNavn = "{new} ')
    return text


def _rewrite_title(title: str, prefix_map: dict[str, str]) -> str:
    for old, new in prefix_map.items():
        if not old or old == new:
            continue
        if title == f"Modul:{old}":
            return f"Modul:{new}"
        if title.startswith(f"Modul:{old}/"):
            return f"Modul:{new}/" + title[len(f"Modul:{old}/"):]
        if title == f"Mal:{old}":
            return f"Mal:{new}"
        if title.startswith(f"Mal:{old} "):
            return f"Mal:{new} " + title[len(f"Mal:{old} "):]
        if title.startswith(f"Mal:{old}/"):
            return f"Mal:{new}/" + title[len(f"Mal:{old}/"):]
    return title


def _rewrite_for_prefix(text: str, prefix: str) -> str:
    """Rewrite internal Modul:Infoboks/* references cleanly to Modul:<prefix>/*."""
    return _rewrite_for_prefix_map(text, {"Infoboks": prefix})


def _sha256(text: str) -> str:
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


def _safe_filename(index: int, title: str, model: str) -> str:
    ext_map = {
        "Scribunto": ".lua",
        "json": ".json",
        "sanitized-css": ".css",
        "wikitext": ".wikitext",
    }
    ext = ext_map.get(model, ".txt")
    slug = title.replace(":", "_").replace("/", "_").replace(" ", "_")
    slug = slug.replace("<", "").replace(">", "")
    if slug.endswith(ext):
        slug = slug[: -len(ext)]
    return f"{index:03d}_{slug}{ext}"


def _dependency_rank(title: str, model: str) -> tuple[int, str]:
    """Order pages so data/CSS/core dependencies come before consumers and templates."""
    if title.startswith("Modul:WikidataKjerne/data/") or (title.startswith("Modul:") and model in ("json", "sanitized-css")):
        if title.startswith("Modul:WikidataKjerne/data/"):
            return (0, title)
        return (1, title)
    if title == "Modul:WikidataKjerne/oppslag":
        return (2, title)
    if title.startswith("Modul:WikidataKjerne/"):
        return (3, title)
    if title == "Modul:WikidataKjerne":
        return (4, title)
    if title.startswith("Modul:Infoboks/") or "/felles/" in title:
        return (5, title)
    if title.startswith("Modul:Tabell/format/"):
        return (6, title)
    if title.startswith("Modul:Tabell/"):
        return (7, title)
    if title.startswith("Modul:Datoside/"):
        return (8, title)
    if title.startswith("Modul:Wikidatalenker/"):
        return (8, title)
    if title.startswith("Modul:"):
        if title == "Modul:Befolkning":
            # Depends on Modul:Wikidatatekst
            return (10, title)
        return (9, title)
    if title.startswith("Mal:") and not title.endswith("/dok"):
        return (20, title)
    if title.endswith("/dok"):
        return (21, title)
    if title.startswith("Kategori:"):
        return (25, title)
    return (30, title)


def _build_demo_specs(prefix: str) -> list[dict[str, str]]:
    modules = {path: (title, model, text) for title, model, text, path in source_pages()
               if title.startswith("Modul:")}
    specs = []
    for i, src in enumerate(DEMO_MODULES, 1):
        title, model, text = modules[WIKI / "Modul" / src]
        specs.append({
            "wiki_title": _rewrite_title(title, {"Infoboks": prefix}),
            "content_model": model,
            "export_rel": f"{i:02d}_" + src.replace("/", "_"),
            "content": _rewrite_for_prefix(text, prefix),
        })
    return specs


def _build_full_specs(prefix_map: dict[str, str]) -> list[dict[str, str]]:
    raw = []
    for title, model, text, _ in source_pages():
        if not (title.startswith("Modul:") or title.startswith("Mal:") or title.startswith("Kategori:")):
            continue
        raw.append((title, model, text))
    # Sort using original titles for predictable dependency ordering
    raw.sort(key=lambda item: _dependency_rank(item[0], item[1]))
    specs = []
    for i, (orig_title, model, text) in enumerate(raw, 1):
        wiki_title = _rewrite_title(orig_title, prefix_map)
        content = _rewrite_for_prefix_map(text, prefix_map)
        specs.append({
            "wiki_title": wiki_title,
            "content_model": model,
            "export_rel": _safe_filename(i, wiki_title, model),
            "content": content,
        })
    return specs


def _render_demo_page(prefix: str) -> str:
    return f"""__NOTOC__
Her kan du sammenligne fire infobokser som henter opplysninger fra Wikidata. Prøv å følge en fotnote fra infoboksen til kilden i referanselisten.

== Biografi (Edvard Munch) ==
{{{{#invoke:{prefix}/motor|vis|biografi|qid=Q41406}}}}
'''Edvard Munch''' – sjekk navnene på fødestedet og dødsstedet. Er dødsårsaken oppgitt? Se etter opplysninger som viser til samme fotnote.
<br style="clear:both;" />

== Forfatter (Henrik Ibsen) ==
{{{{#invoke:{prefix}/motor|vis|forfatter|qid=Q36661}}}}
'''Henrik Ibsen''' – åpne listen over verk og sjekk fotnotene. Står det «Kristiania» ved dødsstedet?
<br style="clear:both;" />

== Person med verv (Jens Stoltenberg) ==
{{{{#invoke:{prefix}/motor|vis|person_med_verv|qid=Q57665}}}}
'''Jens Stoltenberg''' – se hvordan politiske verv og andre opplysninger om personen vises i samme boks.
<br style="clear:both;" />

== Norsk kommune + brødtekst (Oslo) ==
{{{{#invoke:{prefix}/motor|vis|norsk_kommune|qid=Q585}}}}
'''Oslo''' har {{{{#invoke:Wikidatatekst|befolkning|qid=Q585}}}} innbyggere. Sammenlign med folketallet i infoboksen. Viser begge til samme fotnote?
<br style="clear:both;" />

== Norsk rødliste (Fjellrev) ==
{{| class="infobox ib"
! class="ib-tittel" | Fjellrev (rødlistetest)
|-
| class="ib-rad-full-celle" | {{{{#invoke:Rødliste/Wikidata|norsk|qid=Q82738}}}}
|}}
<br style="clear:both;" />

== Referanser ==
{{{{Referanser}}}}
"""


def _render_order_doc(prefix: str, specs: list[dict[str, str]], mode: str = "demo") -> str:
    heading = (
        f"# Slik prøver du `Modul:{prefix}` og `Modul:WikidataKjerne`"
        if mode == "demo"
        else f"# Eksport for synkronisering til no.wikipedia.org (`{prefix}`)"
    )
    lines = [
        heading,
        "",
        "Bruk en egen testwiki eller `--dry-run` i `tools/sync_nowiki.py` før publisering. Sjekk om modulene finnes fra før, slik at du unngår å overskrive noe som er i bruk. Velg innholdsmodellen som står i siste kolonne.",
        "",
        "## Opprettingsrekkefølge",
        "Opprett sidene i rekkefølgen nedenfor. Kopier deretter innholdet i `DEMO_SIDE.wikitext` til sandkassen din. Prøv først avsnittet om Edvard Munch.",
        "",
        "| Steg | Lokal fil i denne mappen | Sidenavn på testwikien | Innholdsmodell |",
        "| ---: | :--- | :--- | :--- |",
    ]
    for i, sp in enumerate(specs, start=1):
        lines.append(f"| {i} | `{sp['export_rel']}` | `{sp['wiki_title']}` | `{sp['content_model']}` |")

    lines.extend(
        [
            "",
            "## Prøv med egne maler",
            f"* `Mal:{prefix} biografi`",
            f"* `Mal:{prefix} forfatter`",
            f"* `Mal:{prefix} person med verv`",
            f"* `Mal:{prefix} norsk kommune`",
            "* `DEMO_SIDE.wikitext` → `Bruker:<ditt_navn>/infoboks-demo` *(tester alt direkte med `#invoke`)*",
            "",
            "## Før du endrer en mal som er i bruk",
            "1. Avtal med dem som vedlikeholder malene, hvordan dere skal prøve endringen og gå tilbake ved feil. Ta vare på revisjonsnumrene.",
            "2. Sammenlign navn, innhold og innholdsmodell med modulene på wikien der malene skal brukes.",
            f"3. Test hver `Modul:{prefix}/…` med alle avhengigheter på en isolert wiki. Behold gamle moduler.",
            "4. Følg prøveplanen i `docs/pilot.md` i prosjektet før du endrer en eksisterende mal.",
            "",
        ]
    )
    return "\n".join(lines)


def _write_manifest(out_dir: Path, specs: list[dict[str, str]]) -> Path:
    manifest = [
        {
            "title": sp["wiki_title"],
            "model": sp["content_model"],
            "file": sp["export_rel"],
            "sha256": _sha256(sp["content"]),
        }
        for sp in specs
    ]
    manifest_path = out_dir / "manifest.json"
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return manifest_path


def export_demo(prefix: str, out_dir: Path) -> list[Path]:
    out_dir.mkdir(parents=True, exist_ok=True)
    specs = _build_demo_specs(prefix)
    written: list[Path] = []

    for sp in specs:
        content = sp["content"]
        # Verify no accidental un-rewritten Modul:Infoboks/ dependency remains
        if "Modul:Infoboks/" in content or ("Infoboks/" in content and "src = " in content):
            raise AssertionError(f"Unrewritten Modul:Infoboks/ reference in {sp['wiki_title']}")
        dest = out_dir / sp["export_rel"]
        dest.write_text(content, encoding="utf-8")
        written.append(dest)

    schemas = [
        ("biografi", f"Mal_{prefix}_biografi.wikitext", f"Mal:{prefix} biografi"),
        ("forfatter", f"Mal_{prefix}_forfatter.wikitext", f"Mal:{prefix} forfatter"),
        ("person_med_verv", f"Mal_{prefix}_person_med_verv.wikitext", f"Mal:{prefix} person med verv"),
        ("norsk_kommune", f"Mal_{prefix}_norsk_kommune.wikitext", f"Mal:{prefix} norsk kommune"),
    ]
    all_manifest_specs = list(specs)
    for schema, fname, title in schemas:
        tcontent = f"<!-- {title} -->\n{{{{#invoke:{prefix}/motor|vis|{schema}}}}}<noinclude>{{{{Dokumentasjon}}}}</noinclude>\n"
        dest = out_dir / fname
        dest.write_text(tcontent, encoding="utf-8")
        written.append(dest)
        all_manifest_specs.append({
            "wiki_title": title,
            "content_model": "wikitext",
            "export_rel": fname,
            "content": tcontent,
        })

    demo_path = out_dir / "DEMO_SIDE.wikitext"
    demo_path.write_text(_render_demo_page(prefix), encoding="utf-8")
    written.append(demo_path)

    order_path = out_dir / "OPPRETTINGSREKKEFOLGE.md"
    order_path.write_text(_render_order_doc(prefix, specs, mode="demo"), encoding="utf-8")
    written.append(order_path)

    written.append(_write_manifest(out_dir, all_manifest_specs))

    credit = out_dir / "ATTRIBUTION.md"
    credit.write_bytes((ROOT / "ATTRIBUTION.md").read_bytes())
    written.append(credit)
    return written


def _build_demo_subpages(prefix: str, base_title: str) -> list[dict[str, str]]:
    """Build 7 focused showcase pages under base_title (e.g. Bruker:Ajarmund/Wikidata)."""
    base = base_title.rstrip("/")
    nav = (
        f"<div style=\"margin-bottom:1em;font-size:90%;\">"
        f"'''[[{base}|Oversikt]]''' · "
        f"[[{base}/Infobokser|Infobokser]] · "
        f"[[{base}/Brødtekst|Brødtekst]] · "
        f"[[{base}/Etterfølgerboks|Etterfølgerboks]] · "
        f"[[{base}/Tabeller|Tabeller]] · "
        f"[[{base}/Eksterne lenker|Eksterne lenker]] · "
        f"[[{base}/Datoside|Datoside]]"
        f"</div>\n\n"
    )

    pages_content: list[tuple[str, str]] = [
        (
            base,
            f"""__NOTOC__
{nav}Dette er en samling demonstrasjoner av det felles Wikidata-rammeverket ([[Modul:WikidataKjerne]]) på tvers av infobokser, løpende tekst, etterfølgerbokser, tabeller, eksterne lenker og datosider. Alle malene deler samme kildeutvalg og gjenbruker fotnoter automatisk.

Prøv gjerne sidene både i lys og mørk modus (<code>?vectornightmode=1</code>) og på mobil.

{{| class="wikitable"
! Demo !! Hva vises? !! Maler / moduler
|-
| '''[[{base}/Infobokser|Infobokser]]''' || Biografi, forfatter, person med verv, norsk kommune, lokal overstyring og norsk rødliste || [[Mal:{prefix} biografi]], [[Mal:{prefix} forfatter]], [[Mal:{prefix} person med verv]], [[Mal:{prefix} norsk kommune]], [[Modul:Rødliste/Wikidata]]
|-
| '''[[{base}/Brødtekst|Brødtekst og fotnoter]]''' || Synkronisert folketall og enkeltfelt i løpende tekst med delte fotnoter || [[Mal:Wikidatatekst]], [[Mal:Wikidata-kilde]]
|-
| '''[[{base}/Etterfølgerboks|Etterfølgerboks]]''' || Verv med forgjenger/etterfølger, sammenslåtte perioder, merknader og ''Sittende'' || [[Mal:Etterfølgerboks]]
|-
| '''[[{base}/Tabeller|Tabeller]]''' || Ordførerliste med <code>|merknader=</code>, generell embetsliste, idrettsresultater, medaljer og bibliografi || [[Modul:Tabell/ordførere]], [[Modul:Tabell/embete]], [[Mal:Svømming finale]], [[Mal:Wikidata-medaljestatistikk]], [[Mal:Bibliografi]]
|-
| '''[[{base}/Eksterne lenker|Eksterne lenker]]''' || Grupperte lenker til norske oppslagsverk, registre, kultur og idrett via <code>P1630</code> || [[Mal:Wikidatalenker]]
|-
| '''[[{base}/Datoside|Datoside]]''' || Kalenderskiftet 1700 (juliansk/gregoriansk), ISO-ukenummer fra 1973, norske helligdager og primstav || [[Mal:Datoside]], [[Modul:Datoside/kalender]]
|}}
""",
        ),
        (
            f"{base}/Infobokser",
            f"""__NOTOC__
{nav}Alle infoboksene under er definert ''deklarativt'' (se f.eks. [[Modul:{prefix}/biografi]]) og kalles med ett enkelt <code>#invoke</code>. Lokale verdier i artikkelen går alltid foran Wikidata.

== Biografi (Edvard Munch) ==
<pre>{{{{{prefix} biografi|qid=Q41406}}}}</pre>
{{{{{prefix} biografi|qid=Q41406}}}}
'''Edvard Munch''' – fødsel/død med historiske stedsnavn, kildeutvalg og felles fotnoter.
<br style="clear:both;" />

== Lokal overstyring og skjuling av felt ==
<pre>{{{{{prefix} biografi
| qid = Q41406
| født = 12. desember 1863 (lokal tekst)
| bilde = uten
}}}}</pre>
{{{{{prefix} biografi
| qid = Q41406
| født = 12. desember 1863 (lokal tekst)
| bilde = uten
}}}}
Her erstatter den lokale teksten fødselsfeltet, og <code>bilde = uten</code> skjuler bildet.
<br style="clear:both;" />

== Forfatter (Henrik Ibsen) ==
<pre>{{{{{prefix} forfatter|qid=Q36661}}}}</pre>
{{{{{prefix} forfatter|qid=Q36661}}}}
'''Henrik Ibsen''' – arver fra biografiskjemaet, viser historisk stedsnavn («Kristiania») og sammenfoldbar liste over verk.
<br style="clear:both;" />

== Person med verv (Jens Stoltenberg) ==
<pre>{{{{{prefix} person med verv|qid=Q57665}}}}</pre>
{{{{{prefix} person med verv|qid=Q57665}}}}
'''Jens Stoltenberg''' – verv gruppert per embete, sammenslåtte sammenhengende perioder og tydelige seksjoner i lys og mørk modus.
<br style="clear:both;" />

== Norsk kommune (Oslo) ==
<pre>{{{{{prefix} norsk kommune|qid=Q585}}}}</pre>
{{{{{prefix} norsk kommune|qid=Q585}}}}
'''Oslo''' – folketall med kildekrav, koordinater og interaktivt Kartographer-kart.
<br style="clear:both;" />

== Norsk rødliste (Fjellrev) ==
<pre>{{{{#invoke:Rødliste/Wikidata|norsk|qid=Q82738}}}}</pre>
{{| class="infobox ib"
! class="ib-tittel" | Fjellrev (rødlistetest)
|-
| class="ib-rad-full-celle" | {{{{#invoke:Rødliste/Wikidata|norsk|qid=Q82738}}}}
|}}
<br style="clear:both;" />

== Referanser ==
{{{{Referanser}}}}
""",
        ),
        (
            f"{base}/Brødtekst",
            f"""__NOTOC__
{nav}[[Mal:Wikidatatekst]] og [[Mal:Wikidata-kilde]] bruker nøyaktig samme utvalgs- og kilderegler som infoboksene. Når samme opplysning vises både i infoboksen og i brødteksten, gjenbrukes fotnoten automatisk.

== Synkronisert folketall og areal + kommuneinfoboks (Oslo) ==
{{{{{prefix} norsk kommune|qid=Q585}}}}
<pre>'''Oslo''' har {{{{Wikidatatekst|felt=befolkning|qid=Q585}}}} innbyggere og et areal på {{{{Wikidatatekst|felt=areal|qid=Q585}}}}.</pre>
'''Oslo''' har {{{{Wikidatatekst|felt=befolkning|qid=Q585}}}} innbyggere og et areal på {{{{Wikidatatekst|felt=areal|qid=Q585}}}}.

Legg merke til at både folketallet og arealet i infoboksen og i setningen over er identiske og deler samme fotnoter i referanselisten.
<br style="clear:both;" />

== Enkeltfelt og reserveverdi ==
<pre>Operahuset i Oslo ble tegnet av {{{{Wikidatatekst|felt=arkitekt|qid=Q43280|reserve=ukjent}}}}.</pre>
Operahuset i Oslo ble tegnet av {{{{Wikidatatekst|felt=arkitekt|qid=Q43280|reserve=ukjent}}}}.

== Bare tall og frittstående fotnote etter punktum ==
<pre>Oslo har {{{{Wikidatatekst|felt=befolkning|qid=Q585|format=tall|ref=nei}}}} innbyggere.{{{{Wikidata-kilde|P1082|qid=Q585}}}}</pre>
Oslo har {{{{Wikidatatekst|felt=befolkning|qid=Q585|format=tall|ref=nei}}}} innbyggere.{{{{Wikidata-kilde|P1082|qid=Q585}}}}

== Referanser ==
{{{{Referanser}}}}
""",
        ),
        (
            f"{base}/Etterfølgerboks",
            f"""__NOTOC__
{nav}[[Mal:Etterfølgerboks]] henter verv (<code>P39</code>) med forgjenger (<code>P1365</code>) og etterfølger (<code>P1366</code>), slår sammen sammenhengende perioder i samme embete og merker nåværende verv for levende personer som ''Sittende''.

== Automatisk etterfølgerboks (Jens Stoltenberg) ==
<pre>{{{{Etterfølgerboks|qid=Q57665}}}}</pre>
{{{{Etterfølgerboks|qid=Q57665}}}}

== Filtrert på ett embete med egen merknad ==
<pre>{{{{Etterfølgerboks
| qid = Q57665
| embete = Q2334076
| merknader =
Q2334076 (2005): Rødgrønn flertallsregjering
}}}}</pre>
{{{{Etterfølgerboks
| qid = Q57665
| embete = Q2334076
| merknader =
Q2334076 (2005): Rødgrønn flertallsregjering
}}}}

== Referanser ==
{{{{Referanser}}}}
""",
        ),
        (
            f"{base}/Tabeller",
            f"""__NOTOC__
{nav}Alle tabeller bruker [[Modul:Tabell/motor]] og det felles stilarket [[Modul:Tabell/styles.css]] (mørk modus, tabellnumre, kompakt mobilvisning). Redaksjonelle merknader kan legges til med <code>|merknader=</code> uten å endre Wikidata.

== Ordførerliste (Brønnøy) med redaksjonell tidslinjemerknad ==
<pre>{{{{#invoke:Tabell/motor|vis|ordførere
| kommune = Q112855
| merknader =
1940–1945: Eksempel på egen merknadsrad i tidslinjen
}}}}</pre>
{{{{#invoke:Tabell/motor|vis|ordførere
| kommune = Q112855
| merknader =
1940–1945: Eksempel på egen merknadsrad i tidslinjen
}}}}

== Generell embetsliste (uten egen Lua-modul) ==
<pre>{{{{#invoke:Tabell/motor|vis|embete
| qid = Q2334076
| elementer = Q57665
| merknader =
Q57665 (2005): Rødgrønn flertallsregjering
}}}}</pre>
{{{{#invoke:Tabell/motor|vis|embete
| qid = Q2334076
| elementer = Q57665
| merknader =
Q57665 (2005): Rødgrønn flertallsregjering
}}}}

== Idrettsresultater (Svømmefinale) ==
<pre>{{{{Svømming finale|qid=Q117156561}}}}</pre>
{{{{Svømming finale|qid=Q117156561}}}}

== Medaljestatistikk ==
<pre>{{{{Wikidata-medaljestatistikk|qid=Q113553536}}}}</pre>
{{{{Wikidata-medaljestatistikk|qid=Q113553536}}}}

== Bibliografi fra oppskrift (uten Lua) ==
<pre>{{{{Bibliografi|qid=Q36661|elementer=Q669694}}}}</pre>
{{{{Bibliografi|qid=Q36661|elementer=Q669694}}}}

== Referanser ==
{{{{Referanser}}}}
""",
        ),
        (
            f"{base}/Eksterne lenker",
            f"""__NOTOC__
{nav}[[Mal:Wikidatalenker]] henter autoritative identifikatorer fra Wikidata og bygger lenker ut fra <code>P1630</code>-lenkemaler, gruppert for norsk Wikipedia (oppslagsverk, registre, kultur og idrett).

== Gruppert med overskrifter (Edvard Munch) ==
<pre>{{{{Wikidatalenker|qid=Q41406|overskrift=ja}}}}</pre>
{{{{Wikidatalenker|qid=Q41406|overskrift=ja}}}}

== Filtrert på oppslagsverk og registre (Jens Stoltenberg) ==
<pre>{{{{Wikidatalenker|qid=Q57665|grupper=oppslagsverk,registre|nettsted=nei}}}}</pre>
{{{{Wikidatalenker|qid=Q57665|grupper=oppslagsverk,registre|nettsted=nei}}}}
""",
        ),
        (
            f"{base}/Datoside",
            f"""__NOTOC__
{nav}[[Mal:Datoside]] kombinerer Listeria-indekser med [[Modul:Datoside/kalender]] og [[Modul:Datoside/kalender.json]] (norsk kalenderskille 1. mars 1700, påskeformel, historiske helligdager, primstav og automatisk ISO-ukenummer fra 1973).

== Overgangen til gregoriansk kalender i Danmark-Norge (1700) ==
18. februar 1700 var siste julianske dag; neste dag var 1. mars 1700 (år 1700 hadde 355 dager):
<pre>{{{{Datoside|dato=1700-02-18|ramme=ja|navigasjon=ja}}}}</pre>
{{{{Datoside|dato=1700-02-18|ramme=ja|navigasjon=ja}}}}

<pre>{{{{Datoside|dato=1700-03-01|ramme=ja|navigasjon=ja}}}}</pre>
{{{{Datoside|dato=1700-03-01|ramme=ja|navigasjon=ja}}}}

== Moderne dato med automatisk ISO-ukenummer (fra 1973) og primstav ==
<pre>{{{{Datoside|dato=2024-07-29|navigasjon=nei}}}}</pre>
{{{{Datoside|dato=2024-07-29|navigasjon=nei}}}}

== Historiske helligdagsgrenser (17. mai 1814 vs. 1810) ==
<pre>{{{{Datoside|dato=1814-05-17|navigasjon=nei}}}}</pre>
{{{{Datoside|dato=1814-05-17|navigasjon=nei}}}}
""",
        ),
    ]

    specs: list[dict[str, str]] = []
    for idx, (title, content) in enumerate(pages_content, 1):
        specs.append({
            "wiki_title": title,
            "content_model": "wikitext",
            "export_rel": _safe_filename(900 + idx, title, "wikitext"),
            "content": content,
        })
    return specs


def export_wiki(
    out_dir: Path,
    prefix_map: dict[str, str] | None = None,
    mode: str = "full",
    prefix: str = "InfoboksV2",
    demo_base: str | None = None,
) -> list[Path]:
    """Export either the full wiki module/template set or the infobox demo subset.

    By default only ``Infoboks`` is prefixed to ``InfoboksV2``. ``Datoside``,
    ``Datoside/*``, and ``Mal:Datoside`` stay unprefixed unless explicitly mapped.
    When ``demo_base`` is set (e.g. ``Bruker:Ajarmund/Wikidata``), 7 showcase pages
    are also written and included in ``manifest.json``.
    """
    if mode == "demo" and not demo_base and (prefix_map is None or prefix_map == {"Infoboks": prefix}):
        return export_demo(prefix, out_dir)

    effective_map = dict(prefix_map) if prefix_map is not None else {"Infoboks": prefix}
    out_dir.mkdir(parents=True, exist_ok=True)
    specs = _build_full_specs(effective_map) if mode == "full" else _build_demo_specs(prefix)
    infobox_target = effective_map.get("Infoboks")
    if demo_base:
        specs.extend(_build_demo_subpages(infobox_target or prefix, demo_base))
    written: list[Path] = []

    for sp in specs:
        content = sp["content"]
        if infobox_target and infobox_target != "Infoboks":
            if "Modul:Infoboks/" in content:
                raise AssertionError(f"Unrewritten Modul:Infoboks/ reference in {sp['wiki_title']}")
        dest = out_dir / sp["export_rel"]
        dest.write_text(content, encoding="utf-8")
        written.append(dest)

    demo_path = out_dir / "DEMO_SIDE.wikitext"
    demo_path.write_text(_render_demo_page(infobox_target or prefix), encoding="utf-8")
    written.append(demo_path)

    order_path = out_dir / "OPPRETTINGSREKKEFOLGE.md"
    order_path.write_text(_render_order_doc(infobox_target or prefix, specs, mode=mode), encoding="utf-8")
    written.append(order_path)

    written.append(_write_manifest(out_dir, specs))

    credit = out_dir / "ATTRIBUTION.md"
    credit.write_bytes((ROOT / "ATTRIBUTION.md").read_bytes())
    written.append(credit)
    return written


def _parse_prefix_map(items: list[str], prefix: str, prefix_all: bool) -> dict[str, str]:
    mapping: dict[str, str] = {"Infoboks": prefix}
    if prefix_all:
        # Leave Datoside unprefixed (already migrated to V2 on no.wikipedia.org)
        suffix = prefix.removeprefix("Infoboks") or "V2"
        for mod in ("WikidataKjerne", "Tabell", "Wikidatatekst", "Befolkning", "Etterfølgerboks", "Wikidatalenker", "Medaljer"):
            mapping[mod] = f"{mod}{suffix}"
    for item in items:
        if "=" not in item:
            raise ValueError(f"Invalid --prefix-map entry (expected Old=New): {item!r}")
        old, new = item.split("=", 1)
        mapping[old.strip()] = new.strip()
    return mapping


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate rewritten MediaWiki export bundle for no.wikipedia.org.")
    parser.add_argument("--mode", choices=("full", "demo"), default="full", help="Export full wiki set or demo subset (default: full)")
    parser.add_argument("--prefix", default="InfoboksV2", help="Namespace prefix for Infoboks (default: InfoboksV2)")
    parser.add_argument("--prefix-map", action="append", default=[], help="Additional Old=New prefix rewrite (repeatable)")
    parser.add_argument("--prefix-all", action="store_true", help="Also suffix non-Infoboks modules (keeps Datoside unprefixed)")
    parser.add_argument("--demo-base", default=None, help="Include 7 showcase pages under this Bruker: base title (e.g. Bruker:Ajarmund/Wikidata)")
    parser.add_argument("--out", default=None, help="Output directory (default: export/<prefix>)")
    args = parser.parse_args()

    out_dir = Path(args.out) if args.out else (ROOT / "export" / args.prefix)
    if not out_dir.is_absolute():
        out_dir = ROOT / out_dir

    prefix_map = _parse_prefix_map(args.prefix_map, args.prefix, args.prefix_all)
    written = export_wiki(out_dir, prefix_map=prefix_map, mode=args.mode, prefix=args.prefix, demo_base=args.demo_base)
    print(f"Exported {len(written)} files (mode={args.mode}, prefix={args.prefix}) to {out_dir}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
