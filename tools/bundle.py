"""Build a deterministic, review-only archive of wiki pages. No network or writes to a wiki."""
import argparse
import hashlib
import json
import re
import tomllib
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
WIKI = ROOT / "wiki"
NAMES = {
    "Rodliste_Wikidata": "Rødliste/Wikidata", "Tabell/lop": "Tabell/løp", "Tabell/ordforere": "Tabell/ordførere",
    "Datoside_radmal": "Datoside/radmal", "Datoside_sporring": "Datoside/spørring",
    "Datoside_data": "Datoside/data/<YYYY-MM-DD>", "Wikidataindeks_rad": "Wikidataindeks/rad",
    "Utgivelser_etter_aar": "Utgivelser etter år", "Infoboks_prove": "Infoboks prøve",
    "Wikidataindeks_v1": "Wikidataindeks/v1",
    "Wikidataindeks_v1_dato": "Wikidataindeks/v1/dato/<YYYY-MM-DD>",
    "Wikidataindeks_v1_sporring": "Wikidataindeks/v1/spørring",
    "Wikidataindeks_v1_P50": "Wikidataindeks/v1/P50/<QID>",
    "Wikidataindeks_v1_P54": "Wikidataindeks/v1/P54/<QID>/<YYYY-MM-DD>",
    "Wikidataindeks_v1_P39": "Wikidataindeks/v1/P39/<QID>/<FRA>/<TIL>",
    "Wikidataindeks_P54": "Wikidataindeks/P54/<QID>/<YYYY-MM-DD>",
    **{f"Wikidataindeks_{p}": f"Wikidataindeks/{p}/<QID>" for p in ("P50", "P131", "P629")},
}
MODELS = {".wikitext": "wikitext", ".css": "sanitized-css", ".lua": "Scribunto", ".json": "json"}


def pages():
    for path in sorted(p for p in WIKI.rglob("*") if p.is_file()):
        content = path.read_text(encoding="utf-8")
        model = MODELS[path.suffix]
        if path.parent == WIKI:
            yield path.stem.replace("_", ":", 1), model, content
            continue
        namespace, name = path.relative_to(WIKI).as_posix().split("/", 1)
        if path.suffix in (".lua", ".wikitext"):
            name = name.removesuffix(path.suffix)
        name = NAMES.get(name, name)
        if namespace == "Mal":
            name = name.replace("Svomming", "Svømming").replace("_", " ")
            parts = re.split(r"^<!-- (Mal:[^>]+/dok) -->\n", content, flags=re.M)
            if len(parts) == 3:
                content, title, doc = parts
                yield title, model, doc
        yield namespace + ":" + name, model, content


def build(output):
    version = tomllib.loads((ROOT / "pyproject.toml").read_text())["project"]["version"]
    manifest, files, seen = [], {}, set()
    for i, (title, model, content) in enumerate(pages(), 1):
        key = title.replace("_", " ")
        if key in seen:
            raise ValueError(f"Duplicate page {key}")
        seen.add(key)
        ext = next(k for k, v in MODELS.items() if v == model)
        path = f"pages/{i:03d}{ext}"
        files[path] = content.encode("utf-8")
        manifest.append(dict(title=title, model=model, file=path, sha256=hashlib.sha256(files[path]).hexdigest()))
    files["manifest.json"] = json.dumps(dict(version=version, pages=manifest), ensure_ascii=False, indent=2).encode()
    for doc in ("ATTRIBUTION.md", "docs/pilot.md", "docs/oppskrifter.md", "docs/samlinger.md",
                "docs/indeksformat.md", "docs/architecture.md"):
        files[doc] = (ROOT / doc).read_bytes()
    output.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(output, "w") as archive:
        for name, data in files.items():
            archive.writestr(zipfile.ZipInfo(name), data, compress_type=zipfile.ZIP_DEFLATED)
    return manifest


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--out", type=Path, required=True)
    pages_written = build(cli.parse_args().out)
    print(f"{len(pages_written)} wiki pages")
