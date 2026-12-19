"""Repeated offline Lua timings and Wikibase call counts for fixed samples."""
import argparse
import json
import math
import statistics
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from harness.indeks import captured_day, events
from harness.fixtures import make_ref, make_snak, make_statement
from harness.scribunto import ScribuntoEnv, WikibaseStore
from tools.compare_nowiki import build_offline_demo_samples


def dense_date_case(count=194):
    """Exercise statement, label and citation rendering for every candidate."""
    day = "2021-10-14"
    store = WikibaseStore()
    keys = []
    for i in range(count):
        qid = f"Q{9000001 + i}"
        keys.append(qid + "@P569")
        source = make_ref({"P854": make_snak("P854", "url", f"https://example.org/person/{i}")})
        birth = make_statement("P569", "time", "+" + day, statement_id=qid + "$birth", references=[source])
        store.add_entity(qid, labels={"nb": f"Testperson {i}"}, claims={"P569": [birth]})
    row = events(day, " ".join(keys))
    pages = {f"Mal:Wikidataindeks/v1/dato/{day}": row}
    return (day + " (synthetic)", store.entities, None, pages, "Datoside", "side", {"dato": day})


def cases():
    oslo = next(s for s in build_offline_demo_samples() if s["schema"] == "norsk_kommune")
    data = ROOT / "tests/data"
    day = "2021-10-14"
    pages = {f"Mal:Wikidataindeks/v1/dato/{day}": captured_day(data / f"datoside/{day}.wikitext")}
    return [
        ("Oslo", oslo["store"].entities, oslo["qid"], {}, "Infoboks/motor", "vis", {1: oslo["schema"]}),
        ("Paris", json.loads((data / "swimming.json").read_text()), "Q117156561", {},
         "WikidataOppskrift", "tabell", {"grunnlag": "individuell_tid"}),
        (day + " (sparse)", json.loads((data / "dates.json").read_text()), None, pages, "Datoside", "side", {"dato": day}),
        dense_date_case(),
    ]


def measure(case, count):
    name, entities, qid, pages, module, function, args = case
    timings = {"cold": [], "warm": []}
    stats = {}
    for _ in range(count):
        store = WikibaseStore(entities=entities, current_qid=qid)
        env = ScribuntoEnv(store=store, pages=pages, page_title=name)
        for phase in timings:
            before = store.wikibase_calls
            result = env.invoke("Modul:" + module, function, args=args)
            if not result or 'class="error"' in result:
                raise RuntimeError(f"Failed to render {name}")
            timings[phase].append(env.last_lua_ms)
            stats[phase] = {"calls": store.wikibase_calls - before, "entities": len(store.accessed_entities)}
    for phase, values in timings.items():
        stats[phase].update(median_ms=round(statistics.median(values), 2),
                            p95_ms=round(sorted(values)[math.ceil(0.95 * count) - 1], 2))
    return {"sample": name, "runs": count, **stats}


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--runs", type=int, default=10)
    n = cli.parse_args().runs
    if n < 1:
        cli.error("--runs must be positive")
    print(json.dumps([measure(case, n) for case in cases()], indent=2))
