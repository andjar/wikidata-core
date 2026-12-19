"""Regression tests from the code review of the simplified layers (December 2026)."""

from __future__ import annotations

import pytest

from harness.fixtures import make_snak as sn, make_statement as st
from harness.indeks import relation
from harness.scribunto import ScribuntoEnv, WikibaseStore, from_lua
from test_samlinger import environment, membership, render

LATEST = dict(grunnlag="samling", relasjon="P54", tidsregel="siste_før", kolonne1="tidspunkt")


def measured(value, precision=11):
    return st("P54", "wikibase-item", "Q1", qualifiers={"P585": sn("P585", "time", value, precision=precision)})


def test_latest_before_accepts_year_precision():
    env = environment([measured(str(y), precision=9) for y in (2015, 2016, 2017)])
    out = render(env, LATEST, elementer="Q2", dato="2018-01-01")
    assert ">2017<" in out and not env.warnings


def test_old_coarse_measurement_does_not_hide_a_clearly_newer_one():
    env = environment([measured("1801", precision=9), measured("2017-06-01")])
    out = render(env, LATEST, elementer="Q2", dato="2018-01-01")
    assert "1. juni 2017" in out and "1801" not in out and not env.warnings


@pytest.mark.parametrize("rows", [
    # A year that contains the latest exact day could be newer.
    [measured("2017", precision=9), measured("2017-06-01")],
    # The search day falls inside the coarse measurement.
    [measured("2016-06-01"), measured("2018", precision=9)],
])
def test_latest_before_stays_cautious_when_order_is_unknown(rows):
    env = environment(rows)
    assert render(env, LATEST, elementer="Q2", dato="2018-01-01") == "Ingen treff."
    assert env.warnings


def test_latest_before_still_rejects_future_and_undated():
    env = environment([measured("2017-06-01"), measured("2019-06-01")])
    assert "2017" in render(env, LATEST, elementer="Q2", dato="2018-01-01")
    env = environment([measured("2017-06-01"), membership("4")])
    assert render(env, LATEST, elementer="Q2", dato="2018-01-01") == "Ingen treff."


def test_index_rows_are_read_whatever_the_case_of_the_template_name():
    row = relation("Q1", "P54", "Q2").replace("{{Wikidataindeks/v1", "{{wikidataindeks/v1")
    env = environment([membership("9")], pages={"A": row})
    out = render(env, dict(grunnlag="samling", relasjon="P54", tidsregel="på_dato"), data="A", dato="2018-06-01")
    assert "Ada" in out
    prefixed = relation("Q1", "P54", "Q2").replace("{{Wikidataindeks/v1", "{{Mal:Wikidataindeks/v1")
    env = environment([membership("9")], pages={"A": prefixed})
    assert "Ada" in render(env, dict(grunnlag="samling", relasjon="P54", tidsregel="på_dato"), data="A",
                            dato="2018-06-01")


def test_old_row_format_in_lower_case_is_still_rejected():
    page = "{{wikidataindeks/rad|gruppe=Q1|antall=1|liste=Q2@P54}}\n" + relation("Q1", "P54", "Q2")
    env = environment([membership("9")], pages={"A": page})
    out = render(env, dict(grunnlag="samling", relasjon="P54"), data="A")
    assert "ukjent radformat" in out


def test_inline_values_use_a_norwegian_list():
    store = WikibaseStore(current_qid="Q1")
    store.add_entity("Q1", claims={"P84": [st("P84", "wikibase-item", q) for q in ("Q2", "Q3", "Q4")]})
    for q, name in (("Q2", "Ada"), ("Q3", "Bo"), ("Q4", "Cy")):
        store.add_entity(q, labels={"nb": name})
    env = ScribuntoEnv(store=store)
    out = env.invoke("Modul:Wikidatatekst", "vis", parent_args={"felt": "arkitekt", "referanser": "nei"})
    assert out == "Ada, Bo og Cy"


def test_millennium_and_local_decade_precision():
    env = ScribuntoEnv(store=WikibaseStore(current_qid="Q1"))
    dato = env.lua.globals().require("Modul:WikidataKjerne/dato")
    assert dato.formaterTid(env.to_lua({"time": "+2000-00-00T00:00:00Z", "precision": 6})) == "2. årtusen"
    assert dato.formaterTid(env.to_lua({"time": "+1001-00-00T00:00:00Z", "precision": 6})) == "2. årtusen"
    decade = from_lua(dato.lokalTilTidVerdi("1850-årene"))
    century = from_lua(dato.lokalTilTidVerdi("1800-tallet"))
    assert decade["precision"] == 8 and century["precision"] == 7


def test_infobox_tracking_categories_follow_a_fixed_order():
    store = WikibaseStore(current_qid="Q1")
    store.add_entity("Q1", labels={"nb": "Test"})
    env = ScribuntoEnv(store=store)
    out = env.invoke("Modul:Infoboks/motor", "vis", args={"1": "bygning.json"},
                     parent_args={"wikidata": "nei", "arkitekt": "uten"})
    first = out.index("[[Kategori:Artikler hvor parameter spesifisert som uten]]")
    second = out.index("[[Kategori:Artikler hvor Wikidata er deaktivert i infoboks]]")
    assert first < second


def test_building_list_is_sorted_by_name_not_by_qid_text():
    store = WikibaseStore(current_qid="Q1")
    store.add_entity("Q1", labels={"nb": "Kommune"})
    for qid, name in (("Q10", "Bryggen"), ("Q9", "Aker brygge")):
        store.add_entity(qid, labels={"nb": name}, claims={
            "P31": [st("P31", "wikibase-item", "Q41176")],
            "P131": [st("P131", "wikibase-item", "Q1")],
        })
    env = ScribuntoEnv(store=store, pages={"A": relation("Q1", "P131", "Q10 Q9")})
    out = render(env, dict(grunnlag="bygninger", kolonne1="tittel"), data="A")
    assert out.index("Aker brygge") < out.index("Bryggen")
