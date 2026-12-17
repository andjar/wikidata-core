"""Run a sports table module (original or new) against the EM 2026 snapshot. Used by tests and for comparison."""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))

from harness.scribunto import ScribuntoEnv  # noqa: E402
from harness.wikidata_utdrag import load_utdrag  # noqa: E402

DATA = Path(__file__).resolve().parent / "data" / "em2026_compact.json"

HENDELSER = {
    "100m": ("Q140885764", "EM i friidrett 2026 – 100 meter menn"),
    "stafett": ("Q140967399", "EM i friidrett 2026 – 4 × 400 m stafett blandet"),
    "kule": ("Q140948313", "EM i friidrett 2026 – Kulestøt menn"),
}


def mal_stub(name: str, args: dict[str, str]) -> str:
    """Deterministic stand-in for {{flagg}} and the medal templates, so outputs can be compared."""
    n = name.strip().lower()
    if n == "flagg":
        return f"⟦flagg:{args.get('1','')}→{args.get('lenke','')}|{args.get('lenketekst','')}⟧"
    if n in ("gold01", "silver02", "bronze03"):
        return f"⟦{n}⟧"
    return "{{" + name + "}}"


def miljo(hendelse: str, wiki_dir: Path, allow_get_entity: bool) -> ScribuntoEnv:
    qid, tittel = HENDELSER[hendelse]
    store = load_utdrag(DATA, current_qid=qid)
    store.allow_get_entity = allow_get_entity
    return ScribuntoEnv(store=store, wiki_dir=wiki_dir, page_title=tittel, template_expander=mal_stub)


def kjor(modul: str, hendelse: str, wiki_dir: Path, *, args=None, allow_get_entity=False):
    env = miljo(hendelse, wiki_dir, allow_get_entity)
    out = env.invoke(modul, "main" if "SportsResults" in modul else "vis", args=args or {}, parent_args={})
    return out, env


def tabellrader(html: str) -> list[list[str]]:
    """Table cells as plain-ish text: strip markers and ref tags removed, whitespace collapsed."""
    rows = []
    for tr in re.findall(r"<tr[^>]*>(.*?)</tr>", html, re.S):
        cells = re.findall(r"<t[hd][^>]*>(.*?)</t[hd]>", tr, re.S)
        rows.append([re.sub(r"\s+", " ", re.sub(r"\x7f'\"`UNIQ--ref-[^`]+`\"'\x7f", "", c)).strip() for c in cells])
    return rows


if __name__ == "__main__":
    modul, hendelse = sys.argv[1], sys.argv[2]
    orig = len(sys.argv) > 3 and sys.argv[3] == "original"
    wiki = Path(__file__).resolve().parent / "original" if orig else ROOT / "wiki"
    out, env = kjor(modul, hendelse, wiki, allow_get_entity=orig)
    for r in tabellrader(out):
        print(" | ".join(r))
    acc = env.store.entity_accesses if hasattr(env.store, "entity_accesses") else None
    print(f"\n[entiteter lastet: {len(env.store.accessed_entities) if hasattr(env.store,'accessed_entities') else '?'}; aspekter: {sorted(set(a for _, a in env.store.entity_usage))}]")
