"""Read-only inventory of live infobox parameter names. Never stores article text."""
import argparse
import json
import sys
import time
from pathlib import Path

import httpx
import mwparserfromhell

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from tools.generate_templatedata import build_infobox_templatedata, ScribuntoEnv


def inspect(text, schemas):
    templates = mwparserfromhell.parse(text).filter_templates(recursive=False)
    for template in templates:
        name = str(template.name).strip().replace("_", " ").lower()
        if not name.startswith("infoboks"):
            continue
        schema = "biografi"
        if "kommune" in name:
            schema = "norsk_kommune"
        elif "forfatter" in name:
            schema = "forfatter"
        elif any(s in name for s in ("politiker", "verv", "statsminister")):
            schema = "person_med_verv"
        params = [str(p.name).strip() for p in template.params if str(p.value).strip()]
        return dict(template=name, proposed=schema, populated=len(params),
                    unknown=sorted(set(params) - schemas[schema]),
                    repeated=sorted({k for k in params if params.count(k) > 1}))
    return {"status": "no top-level infobox"}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--titles", type=Path, default=ROOT / "tools/pilot.txt")
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    env = ScribuntoEnv()
    schemas = {}
    for name in ["biografi", "forfatter", "person_med_verv", "norsk_kommune"]:
        fields = build_infobox_templatedata(env, name)["params"]
        schemas[name] = set(fields) | {a for f in fields.values() for a in f.get("aliases", [])}
    rows = []
    headers = {"User-Agent": "WikidataCorePilot/0.2 (https://github.com/andjar/wikidata-core)"}
    with httpx.Client(headers=headers, timeout=15, follow_redirects=True) as client:
        for title in args.titles.read_text(encoding="utf-8").splitlines():
            if not title.strip():
                continue
            time.sleep(1)
            try:
                response = client.get("https://no.wikipedia.org/w/index.php", params={"title": title, "action": "raw"})
                response.raise_for_status()
                row = inspect(response.text, schemas)
                row["modified"] = response.headers.get("last-modified")
            except httpx.HTTPError as exc:
                row = {"status": str(exc)}
            rows.append({"title": title, **row})
            if "429" in row.get("status", ""):
                break
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(rows, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
