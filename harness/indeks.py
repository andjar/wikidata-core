"""Create v1 rows for offline tests. Keep historical Listeria captures untouched."""
import re
from pathlib import Path


def row(fields, **overrides):
    params = (f"| {k} = {v}" for k, v in {**fields, **overrides}.items() if v is not None)
    return "{{Wikidataindeks/v1\n" + "\n".join(params) + "\n}}"


def relation(group, pid, items, **scope):
    ids = items.split()
    return row(dict(type="relasjon", gruppe=group, egenskap=pid, antall=len(set(ids)),
                    nokler=len(ids), liste=" ".join(f"{q}@{pid}" for q in ids)), **scope)


def events(day, keys, group="Q5", **overrides):
    ids = {k.split("@")[0] for k in keys.split()}
    return row(dict(type="hendelser", gruppe=group, dato=day, liste=keys,
                    antall=len(ids), nokler=len(keys.split())), **overrides)


def captured_day(path: Path):
    text = path.read_text(encoding="utf-8")
    rows = []
    for body in re.findall(r"{{Datoside/radmal\s*\|([^{}]+)}}", text):
        fields = {k.strip(): v.strip() for k, v in (part.split("=", 1) for part in body.split("|"))}
        rows.append(events(path.stem, fields["liste"], fields["kid"], antall=fields["antall"]))
    if len(rows) != text.count("{{Datoside/radmal") or not rows:
        raise ValueError(f"Incomplete date fixture: {path}")
    return "\n".join(rows)
