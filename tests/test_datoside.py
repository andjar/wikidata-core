"""The index supplies candidates. Only current statements may reach the reader."""
import json
from pathlib import Path

import pytest

from harness.fixtures import make_ref, make_snak, make_statement
from harness.scribunto import ScribuntoEnv, WikibaseStore

DATA = Path(__file__).parent / "data"


def render(day, rows=None, store=None, **args):
    if rows is None:
        rows = (DATA / "datoside" / f"{day}.wikitext").read_text()
    if store is None:
        store = WikibaseStore(entities=json.loads((DATA / "dates.json").read_text()))
    env = ScribuntoEnv(store=store, pages={"Mal:Datoside/data/" + day: rows})
    return env.invoke("Modul:Datoside", "side", parent_args={"dato": day, **args}), env


@pytest.mark.parametrize("path", sorted((DATA / "datoside").glob("*.wikitext")))
def test_captured_rows(path):
    out, env = render(path.stem)
    assert 'class="error"' not in out
    if path.stem == "1940-04-10":
        assert "Østbye" in out and "gikk fra" in out
    if path.stem == "2021-10-14":
        assert len(env.store.accessed_entities) < 350


def test_manual_replacement_of_one_event():
    out, _ = render("1940-04-08", utelat_hendelse="Q475557@P730", erstatning="eksplisitt",
                    hendelser="* Lokal omtale", uke="ja")
    assert "P730" not in out and "Rio de Janeiro" in out and "Lokal omtale" in out and "uke 15" in out


def test_dates_and_year_boundaries():
    empty = "{{Datoside/radmal|kid=Q5|antall=0|liste=}}"
    for day in ("2023-02-29", "2024-13-01", "2020-04-31", "2024-01-00"):
        assert 'class="error"' in render(day, empty)[0]
    assert "31. desember 1999" in render("2000-01-01", empty)[0]
    assert "1. mars 2024" in render("2024-02-29", empty)[0]


def test_combined_appointment_preserves_both_references():
    store = WikibaseStore()
    claims = []
    for pid, qid in [("P580", "Q2"), ("P582", "Q3")]:
        ref = make_ref({"P854": make_snak("P854", "url", "https://example.org/" + pid)})
        claims.append(make_statement("P39", "wikibase-item", qid, statement_id=pid, references=[ref],
                                     qualifiers={pid: make_snak(pid, "time", "+2000-01-01")}))
    store.add_entity("Q1", claims={"P39": claims})
    rows = "{{Datoside/radmal|kid=Q5|antall=1|liste=Q1@P39:P580 Q1@P39:P582}}"
    out, env = render("2000-01-01", rows, store)
    assert "gikk fra" in out
    assert sum(tag[0] == "ref" for tag in env.strip_markers.values()) == 2
    for wrong in ["-2000-01-01", "+2000-01-02"]:
        claims[0]["qualifiers"]["P580"] = [make_snak("P580", "time", wrong)]
        assert "gikk fra" not in render("2000-01-01", rows, store)[0]


def test_reader_ignores_noise_checks_counts_and_preserves_membership():
    pages = {
        "a": "<!--{{/radmal|kid=Q1}}-->{{Annen|kid=Q1}}{{/radmal|kid=Q1|posisjoner=Q2|ordforere=Q3}}",
        "b": "{{Wikidataindeks/rad|gruppe=Q1|antall=1|liste=Q5@P39:P580 Q5@P39:P582}}",
        "c": "{{Wikidataindeks/rad|gruppe=Q2|liste=Q5 Q6|gyldig_til=2010-01-01}}",
        "d": "{{Wikidataindeks/rad|gruppe=Q2|liste=Q5|antall=2}}",
    }
    env = ScribuntoEnv(pages=pages)
    reader = env.lua.globals().require("Modul:WikidataKjerne/dataside")
    assert reader.embeter("a", "Q1").elementer[1] == "Q3"
    items, order = reader.les(env.to_lua(["b", "c"]))
    assert len(order) == len(items.Q5.classes) == len(items.Q5.propOrder) == 2
    assert env.warnings
    for key in ["Q0", "Q1@P12:", "Q1@P00", "Q1@P1P2", "Q1foo"]:
        assert reader.nokkel(key) is None
    assert "antall" in reader.les("d")[1]
    assert "fant ikke" in reader.les("missing")[1]


def test_reciprocal_marriage_preserves_both_sources():
    store = WikibaseStore()
    for subject, spouse in [("Q1", "Q2"), ("Q2", "Q1")]:
        ref = make_ref({"P854": make_snak("P854", "url", "https://example.org/" + subject)})
        claim = make_statement("P26", "wikibase-item", spouse, statement_id=subject, references=[ref],
                               qualifiers={"P580": make_snak("P580", "time", "+2000-01-01")})
        store.add_entity(subject, claims={"P26": [claim]})
    rows = "{{Datoside/radmal|kid=Q5|antall=2|liste=Q1@P26:P580 Q2@P26:P580}}"
    out, env = render("2000-01-01", rows, store)
    assert out.count("giftet seg") == 1
    assert sum(tag[0] == "ref" for tag in env.strip_markers.values()) == 2
    for item in store.entities.values():
        item["claims"]["P26"][0]["references"] = []
    assert "giftet seg" not in render("2000-01-01", rows, store, kun_kildebelagt="ja")[0]


@pytest.mark.parametrize("extra", ["|liste=Q2", "|gyldig_til=2023-02-29", "|gyldig_til=2024-13-01"])
def test_malformed_index_does_not_silently_return_partial_results(extra):
    rows = "{{Wikidataindeks/rad|gruppe=Q1|liste=Q2}}{{Wikidataindeks/rad|gruppe=Q1|liste=Q3" + extra + "}}"
    env = ScribuntoEnv(pages={"a": rows})
    reader = env.lua.globals().require("Modul:WikidataKjerne/dataside")
    result, error = reader.les("a")
    assert result is None and "ugyldig" in error


def test_dense_benchmark_renders_every_subject_and_citation():
    from tools.benchmark import dense_date_case

    name, entities, qid, pages, module, function, args = dense_date_case()
    store = WikibaseStore(entities=entities, current_qid=qid)
    env = ScribuntoEnv(store=store, pages=pages, page_title=name)
    out = env.invoke("Modul:" + module, function, args=args)
    assert out.count("Testperson ") == 194
    assert sum(tag == "ref" for tag, _, _ in env.strip_markers.values()) == 194
    assert len(store.accessed_entities) < 350
