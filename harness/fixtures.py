"""Helper factories for building Wikibase JSON-like statement, qualifier, and reference fixtures."""

from __future__ import annotations

from typing import Any


def _time_datavalue(time_str: str, precision: int = 11, calendar: str = "http://www.wikidata.org/entity/Q1985727") -> dict[str, Any]:
    if not time_str.startswith(("+", "-")):
        time_str = "+" + time_str
    if "T" not in time_str:
        # Pad YYYY or YYYY-MM if partial
        parts = time_str[1:].split("-")
        while len(parts) < 3:
            parts.append("00")
        time_str = f"{time_str[0]}{'-'.join(parts)}T00:00:00Z"
    return {
        "type": "time",
        "value": {
            "time": time_str,
            "timezone": 0,
            "before": 0,
            "after": 0,
            "precision": precision,
            "calendarmodel": calendar,
        },
    }


def _entity_datavalue(qid: str) -> dict[str, Any]:
    numeric = int(qid[1:]) if qid and qid[0] in ("Q", "P") and qid[1:].isdigit() else 0
    return {
        "type": "wikibase-entityid",
        "value": {
            "entity-type": "item",
            "numeric-id": numeric,
            "id": qid,
        },
    }


def _quantity_datavalue(amount: int | float | str, unit: str = "1") -> dict[str, Any]:
    s = str(amount)
    if not s.startswith(("+", "-")):
        s = "+" + s
    return {
        "type": "quantity",
        "value": {
            "amount": s,
            "unit": unit,
        },
    }


def _monolingual_datavalue(text: str, language: str = "nb") -> dict[str, Any]:
    return {
        "type": "monolingualtext",
        "value": {
            "text": text,
            "language": language,
        },
    }


def _string_datavalue(text: str) -> dict[str, Any]:
    return {
        "type": "string",
        "value": text,
    }


def make_snak(
    prop: str,
    datatype: str,
    value: Any = None,
    *,
    snaktype: str = "value",
    precision: int = 11,
    language: str = "nb",
    unit: str = "1",
) -> dict[str, Any]:
    """Build a Wikibase snak."""
    snak: dict[str, Any] = {
        "snaktype": snaktype,
        "property": prop,
        "datatype": datatype,
    }
    if snaktype != "value":
        return snak

    if datatype == "wikibase-item":
        snak["datavalue"] = _entity_datavalue(str(value))
    elif datatype == "time":
        snak["datavalue"] = _time_datavalue(str(value), precision=precision)
    elif datatype == "quantity":
        snak["datavalue"] = _quantity_datavalue(value, unit=unit)
    elif datatype == "monolingualtext":
        snak["datavalue"] = _monolingual_datavalue(str(value), language=language)
    else:
        snak["datavalue"] = _string_datavalue(str(value))
    return snak


def make_ref(
    snaks_spec: dict[str, list[dict[str, Any]] | dict[str, Any]],
    *,
    ref_hash: str | None = None,
) -> dict[str, Any]:
    """Build a Wikibase reference block from a mapping of property -> snak or list of snaks."""
    snaks: dict[str, list[dict[str, Any]]] = {}
    order: list[str] = []
    for pid, entry in snaks_spec.items():
        order.append(pid)
        snaks[pid] = entry if isinstance(entry, list) else [entry]
    return {
        "hash": ref_hash or f"ref-{abs(hash(str(sorted(order)))) & 0xffffffff:08x}",
        "snaks": snaks,
        "snaks-order": order,
    }


def make_statement(
    prop: str,
    datatype: str,
    value: Any = None,
    *,
    rank: str = "normal",
    snaktype: str = "value",
    precision: int = 11,
    language: str = "nb",
    unit: str = "1",
    qualifiers: dict[str, list[dict[str, Any]] | dict[str, Any]] | None = None,
    references: list[dict[str, Any]] | None = None,
    statement_id: str | None = None,
) -> dict[str, Any]:
    """Build a full Wikibase statement dictionary."""
    stmt: dict[str, Any] = {
        "id": statement_id or f"stmt-{prop}-{rank}",
        "type": "statement",
        "rank": rank,
        "mainsnak": make_snak(
            prop,
            datatype,
            value,
            snaktype=snaktype,
            precision=precision,
            language=language,
            unit=unit,
        ),
    }
    if qualifiers:
        q_out: dict[str, list[dict[str, Any]]] = {}
        q_order: list[str] = []
        for qpid, qentry in qualifiers.items():
            q_order.append(qpid)
            q_out[qpid] = qentry if isinstance(qentry, list) else [qentry]
        stmt["qualifiers"] = q_out
        stmt["qualifiers-order"] = q_order
    if references:
        stmt["references"] = references
    return stmt
