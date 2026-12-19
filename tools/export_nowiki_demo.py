"""Export ready-to-paste MediaWiki modules, templates, and demo wikitext for no.wikipedia.org."""

from __future__ import annotations

import argparse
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
    "Befolkning.lua",
    "Rodliste_Wikidata.lua",
)


def _rewrite_for_prefix(text: str, prefix: str) -> str:
    """Rewrite internal Modul:Infoboks/* references cleanly to Modul:<prefix>/*."""
    text = text.replace("'Modul:Infoboks/", f"'Modul:{prefix}/")
    text = text.replace('"Modul:Infoboks/', f'"Modul:{prefix}/')
    text = text.replace("-- Modul:Infoboks/", f"-- Modul:{prefix}/")
    text = text.replace("/* Modul:Infoboks/", f"/* Modul:{prefix}/")
    text = text.replace("{{#invoke:Infoboks/", f"{{{{#invoke:{prefix}/")
    return text


def _build_demo_specs(prefix: str) -> list[dict[str, str]]:
    modules = {path: (title, model, text) for title, model, text, path in source_pages()
               if title.startswith("Modul:")}
    specs = []
    for i, src in enumerate(DEMO_MODULES, 1):
        title, model, text = modules[WIKI / "Modul" / src]
        specs.append({
            "wiki_title": title.replace("Modul:Infoboks/", f"Modul:{prefix}/"),
            "content_model": model,
            "export_rel": f"{i:02d}_" + src.replace("/", "_"),
            "content": _rewrite_for_prefix(text, prefix),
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
'''Oslo''' har {{{{#invoke:Befolkning|vis|qid=Q585}}}} innbyggere. Sammenlign med folketallet i infoboksen. Viser begge til samme fotnote?
<br style="clear:both;" />

== Norsk rødliste (Fjellrev) ==
{{| class="infobox ib"
! class="ib-tittel" | Fjellrev (rødlistetest)
|-
| class="ib-rad-full" | {{{{#invoke:Rødliste/Wikidata|norsk|qid=Q82738}}}}
|}}
<br style="clear:both;" />

== Referanser ==
{{{{Referanser}}}}
"""


def _render_order_doc(prefix: str, specs: list[dict[str, str]]) -> str:
    lines = [
        f"# Slik prøver du `Modul:{prefix}` og `Modul:WikidataKjerne`",
        "",
        f"Bruk en egen testwiki. Sjekk om modulene finnes fra før, slik at du unngår å overskrive noe som er i bruk. Velg innholdsmodellen som står i siste kolonne.",
        "",
        "## Prøv biografien om Edvard Munch",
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
            f"* `Mal_{prefix}_biografi.wikitext` → `Mal:{prefix} biografi`",
            f"* `Mal_{prefix}_forfatter.wikitext` → `Mal:{prefix} forfatter`",
            f"* `Mal_{prefix}_person_med_verv.wikitext` → `Mal:{prefix} person med verv`",
            f"* `Mal_{prefix}_norsk_kommune.wikitext` → `Mal:{prefix} norsk kommune`",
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


def export_demo(prefix: str, out_dir: Path) -> list[Path]:
    out_dir.mkdir(parents=True, exist_ok=True)
    specs = _build_demo_specs(prefix)
    written: list[Path] = []

    for sp in specs:
        content = sp["content"]
        # Verify no accidental un-rewritten Modul:Infoboks/ dependency remains
        if "Modul:Infoboks/" in content or "Infoboks/" in content and "src = " in content:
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
    for schema, fname, title in schemas:
        dest = out_dir / fname
        dest.write_text(
            f"<!-- {title} -->\n{{{{#invoke:{prefix}/motor|vis|{schema}}}}}<noinclude>{{{{Dokumentasjon}}}}</noinclude>\n",
            encoding="utf-8",
        )
        written.append(dest)

    demo_path = out_dir / "DEMO_SIDE.wikitext"
    demo_path.write_text(_render_demo_page(prefix), encoding="utf-8")
    written.append(demo_path)

    order_path = out_dir / "OPPRETTINGSREKKEFOLGE.md"
    order_path.write_text(_render_order_doc(prefix, specs), encoding="utf-8")
    written.append(order_path)

    credit = out_dir / "ATTRIBUTION.md"
    credit.write_bytes((ROOT / "ATTRIBUTION.md").read_bytes())
    written.append(credit)
    return written


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate rewritten demo bundle for no.wikipedia.org.")
    parser.add_argument("--prefix", default="InfoboksV2", help="Namespace prefix under Modul: (default: InfoboksV2)")
    parser.add_argument("--out", default=None, help="Output directory (default: export/<prefix>)")
    args = parser.parse_args()

    out_dir = Path(args.out) if args.out else (ROOT / "export" / args.prefix)
    if not out_dir.is_absolute():
        out_dir = ROOT / out_dir

    written = export_demo(args.prefix, out_dir)
    print(f"Exported {len(written)} files for Modul:{args.prefix}/* to {out_dir}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
