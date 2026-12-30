"""Build a deterministic, review-only archive of wiki pages. No network or writes to a wiki."""
import argparse
import hashlib
import json
import posixpath
import re
import subprocess
import tomllib
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
WIKI = ROOT / "wiki"
NAMES = {
    "Rodliste_Wikidata": "Rødliste/Wikidata", "Tabell/lop": "Tabell/løp", "Tabell/ordforere": "Tabell/ordførere",
    "Tabell/svomming.json": "Tabell/svømming.json",
    "Etterfolgerboks": "Etterfølgerboks",
    "Utgivelser_etter_aar": "Utgivelser etter år", "Infoboks_prove": "Infoboks prøve",
    "Wikidataindeks_v1": "Wikidataindeks/v1",
    "Wikidataindeks_v1_dato": "Wikidataindeks/v1/dato/<YYYY-MM-DD>",
    "Wikidataindeks_v1_dato_sporring": "Wikidataindeks/v1/dato/spørring",
    "Wikidataindeks_v1_merkedager": "Wikidataindeks/v1/merkedager",
    "Wikidataindeks_v1_merkedager_sporring": "Wikidataindeks/v1/merkedager/spørring",
    "Wikidataindeks_v1_P39_klasse": "Wikidataindeks/v1/P39/klasse/<QID>",
    "Wikidataindeks_v1_P39_klasse_sporring": "Wikidataindeks/v1/P39/klasse/spørring",
    "Wikidataindeks_v1_klasse": "Wikidataindeks/v1/<PID>/klasse/<QID>",
    "Wikidataindeks_v1_klasse_sporring": "Wikidataindeks/v1/klasse/spørring",
    **{f"Wikidataindeks_v1_{p}": f"Wikidataindeks/v1/{p}/<QID>" for p in ("P50", "P54", "P131", "P629")},
    **{f"Wikidataindeks_v1_{p}_sporring": f"Wikidataindeks/v1/{p}/spørring" for p in ("P50", "P54", "P131", "P629")},
}
MODELS = {".wikitext": "wikitext", ".css": "sanitized-css", ".lua": "Scribunto", ".json": "json"}


def source_pages():
    for path in sorted(p for p in WIKI.rglob("*") if p.is_file()):
        content = path.read_text(encoding="utf-8")
        model = MODELS[path.suffix]
        if path.parent == WIKI:
            yield path.stem.replace("_", ":", 1), model, content, path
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
                yield title, model, doc, path
        yield namespace + ":" + name, model, content, path


def pages():
    for title, model, text, _ in source_pages():
        yield title, model, text


def add_guides(files, destinations):
    """Link to the bundled wiki page or the exact source revision for developer files."""
    guides = {"README.md", "ATTRIBUTION.md", "CHANGELOG.md", "docs/pilot.md", "docs/oppskrifter.md",
              "docs/samlinger.md", "docs/indeksformat.md", "docs/architecture.md", "docs/vedlikeholderguide.md"}
    try:
        revision = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT,
                                           stderr=subprocess.DEVNULL, text=True).strip()
    except (FileNotFoundError, subprocess.CalledProcessError):
        revision = None

    def rewrite(match):
        link = match[1]
        if link.startswith("#") or ":" in link:
            return match[0]
        path, _, anchor = link.partition("#")
        src = posixpath.normpath(posixpath.join(folder, path))
        dest = destinations.get(src, src)
        if dest in files or dest in guides:
            target = posixpath.relpath(dest, folder)
        elif not (ROOT / src).exists():
            raise ValueError(f"Missing link in {guide}: {src}")
        elif revision:
            kind = "tree" if (ROOT / src).is_dir() else "blob"
            target = f"https://github.com/andjar/wikidata-core/{kind}/{revision}/{src}"
        else:
            # Source tarballs may lack git metadata. Keep the filename as plain text.
            return f"] (`{src}`)"
        return "](" + target + ("#" + anchor if anchor else "") + ")"

    for guide in sorted(guides):
        folder = posixpath.dirname(guide) or "."
        text = (ROOT / guide).read_text(encoding="utf-8")
        files[guide] = re.sub(r"\]\(([^\s)]+)\)", rewrite, text).encode()


def build(output):
    version = tomllib.loads((ROOT / "pyproject.toml").read_text())["project"]["version"]
    manifest, files, seen = [], {}, set()
    destinations = {}
    for i, (title, model, content, source) in enumerate(source_pages(), 1):
        key = title.replace("_", " ")
        if key in seen:
            raise ValueError(f"Duplicate page {key}")
        seen.add(key)
        ext = next(k for k, v in MODELS.items() if v == model)
        path = f"pages/{i:03d}{ext}"
        destinations[source.relative_to(ROOT).as_posix()] = path
        files[path] = content.encode("utf-8")
        manifest.append(dict(title=title, model=model, file=path, sha256=hashlib.sha256(files[path]).hexdigest()))
    files["manifest.json"] = json.dumps(dict(version=version, pages=manifest), ensure_ascii=False, indent=2).encode()
    add_guides(files, destinations)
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
