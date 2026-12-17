"""Generate and verify static <templatedata> JSON and /dok pages from Lua schemas."""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

from harness.scribunto import ScribuntoEnv, from_lua

TEMPLATE_SPECS = [
    {
        "schema": "biografi",
        "wikitext_file": ROOT / "wiki" / "Mal" / "Infoboks_biografi.wikitext",
        "title": "Mal:Infoboks biografi",
        "invoke": "{{#invoke:Infoboks/motor|vis|biografi}}",
        "dok_invoke": "{{#invoke:Infoboks/motor|dok|biografi}}",
    },
    {
        "schema": "forfatter",
        "wikitext_file": ROOT / "wiki" / "Mal" / "Infoboks_forfatter.wikitext",
        "title": "Mal:Infoboks forfatter",
        "invoke": "{{#invoke:Infoboks/motor|vis|forfatter}}",
        "dok_invoke": "{{#invoke:Infoboks/motor|dok|forfatter}}",
    },
    {
        "schema": "person_med_verv",
        "wikitext_file": ROOT / "wiki" / "Mal" / "Infoboks_person_med_verv.wikitext",
        "title": "Mal:Infoboks person med verv",
        "invoke": "{{#invoke:Infoboks/motor|vis|person_med_verv}}",
        "dok_invoke": "{{#invoke:Infoboks/motor|dok|person_med_verv}}",
    },
    {
        "schema": "norsk_kommune",
        "wikitext_file": ROOT / "wiki" / "Mal" / "Infoboks_norsk_kommune.wikitext",
        "title": "Mal:Infoboks norsk kommune",
        "invoke": "{{#invoke:Infoboks/motor|vis|norsk_kommune}}",
        "dok_invoke": "{{#invoke:Infoboks/motor|dok|norsk_kommune}}",
    },
]

PROSE_TEMPLATEDATA = {
    "Befolkning": {
        "description": "Viser oppdatert befolkningstall fra Wikidata (P1082) med årstall og automatisk referanse synkronisert med infoboksen.",
        "format": "inline",
        "params": {
            "qid": {
                "label": "Wikidata-ID",
                "description": "Valgfri Q-ID (f.eks. Q585); bruker sidens eget element hvis tom.",
                "type": "string",
            },
            "format": {
                "label": "Format",
                "description": "Visningsformat: tall_og_år (standard), tall, år, dato eller kilde.",
                "type": "line",
                "suggestedvalues": ["tall_og_år", "tall", "år", "dato", "kilde"],
            },
            "ref": {
                "label": "Referanse",
                "description": "Om automatisk kildehenvisning skal inkluderes (ja [standard] eller nei).",
                "type": "line",
                "suggestedvalues": ["ja", "nei"],
            },
            "stor_forbokstav": {
                "label": "Stor forbokstav",
                "description": "Sett til «ja» ved bruk først i setning.",
                "type": "line",
                "suggestedvalues": ["ja", "nei"],
            },
            "maks_alder": {
                "label": "Maks alder (år)",
                "description": "Antall år før tallet merkes som utdatert (standard 10).",
                "type": "number",
            },
            "fallback": {
                "label": "Reserveverdi",
                "description": "Lokal tekst som vises hvis Wikidata mangler kildebelagt folketall.",
                "type": "line",
            },
        },
        "paramOrder": ["qid", "format", "ref", "stor_forbokstav", "maks_alder", "fallback"],
    },
    "Wikidata-kilde": {
        "description": "Setter inn synkronisert <ref>-fotnote fra Wikidata for en gitt egenskap (f.eks. etter punktum i brødtekst).",
        "format": "inline",
        "params": {
            "1": {
                "label": "Egenskap",
                "description": "Wikidata-egenskap (f.eks. P1082).",
                "type": "string",
                "required": True,
            },
            "qid": {
                "label": "Wikidata-ID",
                "description": "Valgfri Q-ID; bruker sidens eget element hvis tom.",
                "type": "string",
            },
        },
        "paramOrder": ["1", "qid"],
    },
}

TEMPLATEDATA_RE = re.compile(r"<templatedata>\s*(.*?)\s*</templatedata>", re.DOTALL)


def build_infobox_templatedata(env: ScribuntoEnv, schema_name: str) -> dict:
    motor = env.lua.globals().require("Modul:Infoboks/motor")
    lua_tbl = motor.templatedataData(schema_name)
    data = from_lua(lua_tbl)
    # Normalize empty Lua arrays/dicts cleanly
    if isinstance(data.get("maps", {}).get("wikidata"), list):
        data["maps"]["wikidata"] = {}
    # Lua tables have no key order: sort so regenerating gives the same file every time
    order = data.get("paramOrder") or []
    params = data.get("params") or {}
    data["params"] = {k: params[k] for k in order if k in params} | {k: params[k] for k in sorted(params) if k not in order}
    wd = (data.get("maps") or {}).get("wikidata") or {}
    data["maps"]["wikidata"] = dict(sorted(wd.items(), key=lambda kv: int(kv[0][1:]) if kv[0][1:].isdigit() else 0))
    return data


def render_wikitext_doc(spec: dict, td_json: dict) -> str:
    pretty = json.dumps(td_json, ensure_ascii=False, indent="\t")
    return (
        f"<!-- {spec['title']} -->\n"
        f"{spec['invoke']}<noinclude>{{{{Dokumentasjon}}}}</noinclude>\n\n"
        f"<!-- {spec['title']}/dok -->\n"
        f"== Parametre ==\n"
        f"{spec['dok_invoke']}\n\n"
        f"<templatedata>\n{pretty}\n</templatedata>\n"
    )


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate or validate static TemplateData JSON.")
    parser.add_argument("--check", action="store_true", help="Verify files match Lua schemas without writing.")
    args = parser.parse_args()

    env = ScribuntoEnv()
    errors: list[str] = []

    for spec in TEMPLATE_SPECS:
        expected_td = build_infobox_templatedata(env, spec["schema"])
        path: Path = spec["wikitext_file"]
        if args.check:
            if not path.is_file():
                errors.append(f"Missing template file: {path}")
                continue
            content = path.read_text(encoding="utf-8")
            m = TEMPLATEDATA_RE.search(content)
            if not m:
                errors.append(f"Missing <templatedata> block in {path}")
                continue
            actual_td = json.loads(m.group(1))
            if actual_td != expected_td:
                errors.append(f"TemplateData drift detected in {path.name}")
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(render_wikitext_doc(spec, expected_td), encoding="utf-8")
            print(f"Wrote {path.relative_to(ROOT)}")

    prose_specs = [
        (
            "Befolkning",
            ROOT / "wiki" / "Mal" / "Befolkning.wikitext",
            "<!-- Mal:Befolkning -->\n{{#invoke:Befolkning|vis}}<noinclude>{{Dokumentasjon}}</noinclude>\n\n<!-- Mal:Befolkning/dok -->\n",
        ),
        (
            "Wikidata-kilde",
            ROOT / "wiki" / "Mal" / "Wikidata-kilde.wikitext",
            "<!-- Mal:Wikidata-kilde -->\n{{#invoke:Befolkning|kilde}}<noinclude>{{Dokumentasjon}}</noinclude>\n\n<!-- Mal:Wikidata-kilde/dok -->\n",
        ),
    ]
    for name, path, header in prose_specs:
        expected_td = PROSE_TEMPLATEDATA[name]
        if args.check:
            if not path.is_file():
                errors.append(f"Missing prose template file: {path}")
                continue
            content = path.read_text(encoding="utf-8")
            m = TEMPLATEDATA_RE.search(content)
            if not m:
                errors.append(f"Missing <templatedata> block in {path}")
                continue
            if json.loads(m.group(1)) != expected_td:
                errors.append(f"TemplateData drift detected in {path.name}")
        else:
            pretty = json.dumps(expected_td, ensure_ascii=False, indent="\t")
            path.write_text(f"{header}<templatedata>\n{pretty}\n</templatedata>\n", encoding="utf-8")
            print(f"Wrote {path.relative_to(ROOT)}")

    if errors:
        for e in errors:
            print(f"ERROR: {e}", file=sys.stderr)
        return 1
    print("All TemplateData files are in sync.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
