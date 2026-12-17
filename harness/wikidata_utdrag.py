"""Load a compact Wikidata snapshot ("utdrag") into a WikibaseStore.

The snapshot format is produced by tools/hent_wikidata_utdrag.js (run in a browser tab on
wikidata.org). It keeps only the properties a module reads, stores each distinct reference
block once, and encodes values compactly:

    "Q123"                      item
    "s:text"                    string / url / external-id (datatype from "dt")
    "q:+10.09|Q11574"           quantity (unit item optional; no unit = "1")
    "t:+2026-08-12T00:00:00Z/11[/J]"  time with precision (/J = Julian calendar)
    "m:nb:text"                 monolingual text
    "~n" / "~s"                 novalue / somevalue
    "j:{...}"                   any other value as raw JSON

Statement: [mainValue, rank (0 | "p" | "d"), qualifiers (0 | {pid: [values]}), [refIds]]
Entity:    [labels {lang: text}, nowiki sitelink | 0, claims {pid: [statements]}, role]
"""

from __future__ import annotations

import hashlib
import json
from pathlib import Path
from typing import Any

from .scribunto import WikibaseStore

ENTITY_URI = "http://www.wikidata.org/entity/"
GREGORIAN = ENTITY_URI + "Q1985727"
JULIAN = ENTITY_URI + "Q1985786"


def _snak(pid: str, code: Any, dtypes: dict[str, str]) -> dict[str, Any]:
    datatype = dtypes.get(pid, "string")
    if code == "~n":
        return {"snaktype": "novalue", "property": pid, "datatype": datatype}
    if code == "~s":
        return {"snaktype": "somevalue", "property": pid, "datatype": datatype}
    code = str(code)
    if code.startswith("Q") and code[1:].isdigit():
        value: Any = {"entity-type": "item", "numeric-id": int(code[1:]), "id": code}
        vtype = "wikibase-entityid"
    elif code.startswith("s:"):
        value, vtype = code[2:], "string"
    elif code.startswith("q:"):
        amount, _, unit = code[2:].partition("|")
        value = {"amount": amount, "unit": (ENTITY_URI + unit) if unit else "1"}
        vtype = "quantity"
    elif code.startswith("t:"):
        parts = code[2:].split("/")
        value = {
            "time": parts[0], "timezone": 0, "before": 0, "after": 0,
            "precision": int(parts[1]),
            "calendarmodel": JULIAN if len(parts) > 2 and parts[2] == "J" else GREGORIAN,
        }
        vtype = "time"
    elif code.startswith("m:"):
        lang, _, text = code[2:].partition(":")
        value, vtype = {"language": lang, "text": text}, "monolingualtext"
    elif code.startswith("j:"):
        value, vtype = json.loads(code[2:]), "unknown"
    else:
        raise ValueError(f"unknown value code {code!r} for {pid}")
    return {"snaktype": "value", "property": pid, "datatype": datatype,
            "datavalue": {"value": value, "type": vtype}}


def load_utdrag(path: str | Path, store: WikibaseStore | None = None, current_qid: str | None = None) -> WikibaseStore:
    data = json.loads(Path(path).read_text(encoding="utf-8"))
    dtypes: dict[str, str] = data.get("dt", {})
    refs_tab: dict[str, dict[str, list[Any]]] = data.get("refs", {})
    store = store or WikibaseStore(current_qid=current_qid)
    if current_qid:
        store.current_qid = current_qid

    def ref_block(ref_id: str) -> dict[str, Any]:
        snaks = {pid: [_snak(pid, v, dtypes) for v in vals] for pid, vals in refs_tab[ref_id].items()}
        digest = hashlib.sha1(json.dumps(refs_tab[ref_id], sort_keys=True).encode()).hexdigest()
        return {"hash": digest, "snaks": snaks, "snaks-order": list(snaks)}

    for qid, (labels, sitelink, claims, _role) in data["e"].items():
        out_claims: dict[str, list[dict[str, Any]]] = {}
        for pid, statements in claims.items():
            lst = []
            for i, st in enumerate(statements):
                main = st[0]
                rank = st[1] if len(st) > 1 else 0
                quals = st[2] if len(st) > 2 else 0
                rids = st[3] if len(st) > 3 else []
                stmt: dict[str, Any] = {
                    "id": f"{qid}${pid}-{i}",
                    "type": "statement",
                    "rank": {0: "normal", "p": "preferred", "d": "deprecated"}[rank or 0],
                    "mainsnak": _snak(pid, main, dtypes),
                }
                if quals:
                    stmt["qualifiers"] = {qp: [_snak(qp, v, dtypes) for v in vals] for qp, vals in quals.items()}
                    stmt["qualifiers-order"] = list(quals)
                if rids:
                    stmt["references"] = [ref_block(r) for r in rids]
                lst.append(stmt)
            out_claims[pid] = lst
        store.add_entity(qid, labels=labels, claims=out_claims, sitelinks={"nowiki": sitelink} if sitelink else {})
    return store
