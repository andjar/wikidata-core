"""Export ready-to-paste MediaWiki modules, templates, and demo wikitext for no.wikipedia.org."""

from __future__ import annotations

import argparse
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
WIKI_MODUL = ROOT / "wiki" / "Modul"


def _rewrite_for_prefix(text: str, prefix: str) -> str:
    """Rewrite internal Modul:Infoboks/* references cleanly to Modul:<prefix>/*."""
    text = text.replace("'Modul:Infoboks/", f"'Modul:{prefix}/")
    text = text.replace('"Modul:Infoboks/', f'"Modul:{prefix}/')
    text = text.replace("-- Modul:Infoboks/", f"-- Modul:{prefix}/")
    text = text.replace("/* Modul:Infoboks/", f"/* Modul:{prefix}/")
    text = text.replace("{{#invoke:Infoboks/", f"{{{{#invoke:{prefix}/")
    return text


def _build_demo_specs(prefix: str) -> list[dict[str, str]]:
    """Ordered list of pages to create on no.wikipedia.org (dependency order)."""
    return [
        # 1. Policy & UI JSON
        {
            "src": "WikidataKjerne/data/i18n.json",
            "export_rel": "01_Modul_WikidataKjerne_data_i18n.json",
            "wiki_title": "Modul:WikidataKjerne/data/i18n.json",
            "content_model": "json",
            "group": "core_minimal",
        },
        {
            "src": "WikidataKjerne/data/kildescore.json",
            "export_rel": "02_Modul_WikidataKjerne_data_kildescore.json",
            "wiki_title": "Modul:WikidataKjerne/data/kildescore.json",
            "content_model": "json",
            "group": "core_minimal",
        },
        dict(src="WikidataKjerne/data/sprak.json", export_rel="02a_Modul_WikidataKjerne_data_sprak.json",
             wiki_title="Modul:WikidataKjerne/data/sprak.json", content_model="json", group="core_minimal"),
        *[
            dict(src=f"WikidataKjerne/{name}.lua", export_rel=f"02{suffix}_Modul_WikidataKjerne_{name}.lua",
                 wiki_title=f"Modul:WikidataKjerne/{name}", content_model="Scribunto", group="core_minimal")
            for suffix, name in [("b", "oppslag"), ("c", "egenskaper"), ("d", "sprak")]
        ],
        # 2. Core Wikidata modules
        {
            "src": "WikidataKjerne/snak.lua",
            "export_rel": "02a_Modul_WikidataKjerne_snak.lua",
            "wiki_title": "Modul:WikidataKjerne/snak",
            "content_model": "Scribunto",
            "group": "core_minimal",
        },
        {
            "src": "WikidataKjerne.lua",
            "export_rel": "03_Modul_WikidataKjerne.lua",
            "wiki_title": "Modul:WikidataKjerne",
            "content_model": "Scribunto",
            "group": "core_minimal",
        },
        {
            "src": "WikidataKjerne/dato.lua",
            "export_rel": "04_Modul_WikidataKjerne_dato.lua",
            "wiki_title": "Modul:WikidataKjerne/dato",
            "content_model": "Scribunto",
            "group": "core_minimal",
        },
        {
            "src": "WikidataKjerne/navn.lua",
            "export_rel": "05_Modul_WikidataKjerne_navn.lua",
            "wiki_title": "Modul:WikidataKjerne/navn",
            "content_model": "Scribunto",
            "group": "core_minimal",
        },
        {
            "src": "WikidataKjerne/kilde.lua",
            "export_rel": "06_Modul_WikidataKjerne_kilde.lua",
            "wiki_title": "Modul:WikidataKjerne/kilde",
            "content_model": "Scribunto",
            "group": "core_minimal",
        },
        {
            "src": "WikidataKjerne/utvalg.lua",
            "export_rel": "07_Modul_WikidataKjerne_utvalg.lua",
            "wiki_title": "Modul:WikidataKjerne/utvalg",
            "content_model": "Scribunto",
            "group": "core_minimal",
        },
        dict(src="WikidataKjerne/rodliste.lua", export_rel="07b_Modul_WikidataKjerne_rodliste.lua",
             wiki_title="Modul:WikidataKjerne/rodliste", content_model="Scribunto", group="core_minimal"),
        {
            "src": "WikidataKjerne/formater.lua",
            "export_rel": "08_Modul_WikidataKjerne_formater.lua",
            "wiki_title": "Modul:WikidataKjerne/formater",
            "content_model": "Scribunto",
            "group": "core_minimal",
        },
        {
            "src": "WikidataKjerne/kategori.lua",
            "export_rel": "09_Modul_WikidataKjerne_kategori.lua",
            "wiki_title": "Modul:WikidataKjerne/kategori",
            "content_model": "Scribunto",
            "group": "core_minimal",
        },
        {
            "src": "WikidataKjerne/definisjon.lua",
            "export_rel": "09a_Modul_WikidataKjerne_definisjon.lua",
            "wiki_title": "Modul:WikidataKjerne/definisjon",
            "content_model": "Scribunto",
            "group": "core_minimal",
        },
        # 3. Infobox styling & shared engine modules under Modul:<prefix>/*
        {
            "src": "Infoboks/styles.css",
            "export_rel": f"10_Modul_{prefix}_styles.css",
            "wiki_title": f"Modul:{prefix}/styles.css",
            "content_model": "sanitized-css",
            "group": "core_minimal",
        },
        {
            "src": "Infoboks/liste.lua",
            "export_rel": f"11_Modul_{prefix}_liste.lua",
            "wiki_title": f"Modul:{prefix}/liste",
            "content_model": "Scribunto",
            "group": "core_minimal",
        },
        {
            "src": "Infoboks/felles/filtre.lua",
            "export_rel": f"12_Modul_{prefix}_felles_filtre.lua",
            "wiki_title": f"Modul:{prefix}/felles/filtre",
            "content_model": "Scribunto",
            "group": "core_minimal",
        },
        {
            "src": "Infoboks/felles/person.lua",
            "export_rel": f"13_Modul_{prefix}_felles_person.lua",
            "wiki_title": f"Modul:{prefix}/felles/person",
            "content_model": "Scribunto",
            "group": "core_minimal",
        },
        {
            "src": "Infoboks/felles/sted.lua",
            "export_rel": f"14_Modul_{prefix}_felles_sted.lua",
            "wiki_title": f"Modul:{prefix}/felles/sted",
            "content_model": "Scribunto",
            "group": "core_minimal",
        },
        {
            "src": "Infoboks/biografi.lua",
            "export_rel": f"15_Modul_{prefix}_biografi.lua",
            "wiki_title": f"Modul:{prefix}/biografi",
            "content_model": "Scribunto",
            "group": "core_minimal",
        },
        {
            "src": "Infoboks/motor.lua",
            "export_rel": f"16_Modul_{prefix}_motor.lua",
            "wiki_title": f"Modul:{prefix}/motor",
            "content_model": "Scribunto",
            "group": "core_minimal",
        },
        # 4. Additional schema families & standalone wrappers
        {
            "src": "Infoboks/forfatter.lua",
            "export_rel": f"17_Modul_{prefix}_forfatter.lua",
            "wiki_title": f"Modul:{prefix}/forfatter",
            "content_model": "Scribunto",
            "group": "extra",
        },
        {
            "src": "Infoboks/person_med_verv.lua",
            "export_rel": f"18_Modul_{prefix}_person_med_verv.lua",
            "wiki_title": f"Modul:{prefix}/person_med_verv",
            "content_model": "Scribunto",
            "group": "extra",
        },
        {
            "src": "Infoboks/norsk_kommune.lua",
            "export_rel": f"19_Modul_{prefix}_norsk_kommune.lua",
            "wiki_title": f"Modul:{prefix}/norsk_kommune",
            "content_model": "Scribunto",
            "group": "extra",
        },
        {
            "src": "Befolkning.lua",
            "export_rel": "20_Modul_Befolkning.lua",
            "wiki_title": "Modul:Befolkning",
            "content_model": "Scribunto",
            "group": "extra",
        },
        {
            "src": "Rodliste_Wikidata.lua",
            "export_rel": "21_Modul_Rodliste_Wikidata.lua",
            "wiki_title": "Modul:Rødliste/Wikidata",
            "content_model": "Scribunto",
            "group": "extra",
        },
    ]


def _render_demo_page(prefix: str) -> str:
    return f"""__NOTOC__
Denne siden demonstrerer den nye felles infoboksplattformen (<code>Modul:{prefix}/*</code> og <code>Modul:WikidataKjerne/*</code>) med ekte data og automatiske CS1-referanser rett fra Wikidata.

== Biografi (Edvard Munch) ==
{{{{#invoke:{prefix}/motor|vis|biografi|qid=Q41406}}}}
'''Edvard Munch''' (test av historisk fødsels-/dødssted, dødsårsak og sammenslåtte kilder fra Wikidata).
<br style="clear:both;" />

== Forfatter (Henrik Ibsen) ==
{{{{#invoke:{prefix}/motor|vis|forfatter|qid=Q36661}}}}
'''Henrik Ibsen''' (test av 1-nivå arv fra biografi, kollapset liste over viktige verk uten skjulte fotnoter, og historisk dødssted ''Kristiania'').
<br style="clear:both;" />

== Person med verv (Jens Stoltenberg) ==
{{{{#invoke:{prefix}/motor|vis|person_med_verv|qid=Q57665}}}}
'''Jens Stoltenberg''' (test av politiske verv og blokk-komposisjon).
<br style="clear:both;" />

== Norsk kommune + brødtekst (Oslo) ==
{{{{#invoke:{prefix}/motor|vis|norsk_kommune|qid=Q585}}}}
'''Oslo''' har {{{{#invoke:Befolkning|vis|qid=Q585}}}} innbyggere. Legg merke til at både infoboksen og folketallet i denne setningen deler nøyaktig samme SSB-fotnote (<code>^ a b</code>) i referanselisten nedenfor.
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
        f"# Opprettingsrekkefølge på no.wikipedia.org (`Modul:{prefix}` + `Modul:WikidataKjerne`)",
        "",
        f"Kontroller alle målsider og avhengigheter før kopiering. Delte moduler kan være i bruk. Bruk en isolert testwiki først og kontroller innholdsmodellen (`json` for `.json`, `sanitized-css` for `.css` og `Scribunto` for Lua-moduler).",
        "",
        "## Rask start: Minimum for biografi-demo",
        "Vil du først teste *Edvard Munch*-eksempelet (`biografi`), opprett filene `01`–`16` (med alle bokstavsteg) i rekkefølge (legg til `17` hvis du også vil teste *Henrik Ibsen* med `forfatter`), og lim inn seksjonen fra `DEMO_SIDE.wikitext` i en brukersandkasse (f.eks. `Bruker:<ditt_navn>/infoboks-demo`):",
        "",
        "| Steg | Lokal fil i denne mappen | Sidenavn på `no.wikipedia.org` | Innholdsmodell |",
        "| ---: | :--- | :--- | :--- |",
    ]
    for i, sp in enumerate(specs, start=1):
        lines.append(f"| {i} | `{sp['export_rel']}` | `{sp['wiki_title']}` | `{sp['content_model']}` |")

    lines.extend(
        [
            "",
            "## Valgfrie testmaler (kun hvis du vil bruke `{{...}}` i tillegg til `#invoke`)",
            f"* `Mal_{prefix}_biografi.wikitext` → `Mal:{prefix} biografi`",
            f"* `Mal_{prefix}_forfatter.wikitext` → `Mal:{prefix} forfatter`",
            f"* `Mal_{prefix}_person_med_verv.wikitext` → `Mal:{prefix} person med verv`",
            f"* `Mal_{prefix}_norsk_kommune.wikitext` → `Mal:{prefix} norsk kommune`",
            "* `DEMO_SIDE.wikitext` → `Bruker:<ditt_navn>/infoboks-demo` *(tester alt direkte med `#invoke`)*",
            "",
            "## Slik flyttes demoen til produksjon senere",
            "1. Avtal prøve og tilbakeføring med malvedlikeholderne. Lagre gjeldende revisjons-ID-er.",
            "2. Sammenlign alle delte moduler og navn med målwikien. Kontroller innholdsmodellene.",
            f"3. Test hver `Modul:{prefix}/…` med alle avhengigheter på en isolert wiki. Behold gamle moduler.",
            "4. Følg docs/pilot.md før eventuell endring av et eksisterende malkall.",
            "",
        ]
    )
    return "\n".join(lines)


def export_demo(prefix: str, out_dir: Path) -> list[Path]:
    out_dir.mkdir(parents=True, exist_ok=True)
    specs = _build_demo_specs(prefix)
    written: list[Path] = []

    for sp in specs:
        raw = (WIKI_MODUL / sp["src"]).read_text(encoding="utf-8")
        content = _rewrite_for_prefix(raw, prefix)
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
