"""Compare the declarative tables (Modul:Tabell/*) with the original SportsResults modules, cell by cell.

Normalises only presentation details that do not change what readers see: [[X|X]] -> [[X]].
Known, intended differences are listed in FORVENTET and reported separately.
Usage: python3 sammenlign.py
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from kjor import ROOT, kjor, tabellrader  # noqa: E402

ORIGINAL = Path(__file__).resolve().parent / "original"

PAR = [
    ("løp", "Modul:SportsResults/IndividueltLøp", "100m"),
    ("stafett", "Modul:SportsResults/Lagstafett", "stafett"),
    ("teknisk", "Modul:SportsResults/Lengde", "kule"),
    ("semifinaler", "Modul:SportsResults/Semifinals/IndividueltLøp", "100m"),
    ("innledende_heat", "Modul:SportsResults/Rounds/IndividueltLøp", "100m"),
]


def norm(c: str) -> str:
    c = re.sub(r"\[\[([^|\]]+)\|\1\]\]", r"[[\1]]", c)
    return c


def titler(html: str) -> list[str]:
    return [t.replace("&#39;", "'") for t in re.findall(r"'''(.+?)'''\s*<table", html)]


def antall_refs(html: str) -> int:
    return len(re.findall(r"UNIQ--ref-", html))


def sammenlign(defn: str, modul: str, hendelse: str, vis=print):
    ny, env_ny = kjor("Modul:Tabell/motor", hendelse, ROOT / "wiki", args={"1": defn})
    gl, env_gl = kjor(modul, hendelse, ORIGINAL, allow_get_entity=True)
    r_ny = [[norm(c) for c in r] for r in tabellrader(ny)]
    r_gl = [[norm(c) for c in r] for r in tabellrader(gl)]
    avvik = []
    if titler(ny) != titler(gl):
        avvik.append(("titler", titler(gl), titler(ny)))
    if len(r_ny) != len(r_gl):
        avvik.append(("antall rader", len(r_gl), len(r_ny)))
    for i, (a, b) in enumerate(zip(r_gl, r_ny)):
        if a != b:
            avvik.append((f"rad {i}", a, b))
    stat = {
        "rader": len(r_ny),
        "entiteter": (len(env_gl.store.accessed_entities), len(env_ny.store.accessed_entities)),
        "getEntity": ("X" in {a for _, a in env_gl.store.entity_usage}, "X" in {a for _, a in env_ny.store.entity_usage}),
        "refs": (antall_refs(gl), antall_refs(ny)),
    }
    return avvik, stat, ny, gl


if __name__ == "__main__":
    for defn, modul, h in PAR:
        avvik, stat, *_ = sammenlign(defn, modul, h)
        print(f"===== {defn} vs {modul}: {stat}")
        for hva, a, b in avvik:
            print(f"  {hva}:")
            if isinstance(a, list) and isinstance(b, list) and len(a) == len(b):
                for j, (x, y) in enumerate(zip(a, b)):
                    if x != y:
                        print(f"     kol {j}: gammel={x[:160]!r}\n            ny   ={y[:160]!r}")
            else:
                print(f"     gammel={str(a)[:300]}\n     ny   ={str(b)[:300]}")
