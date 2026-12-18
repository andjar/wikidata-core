"""The same statement must supply the date, qualifiers and citations in every view."""
import html
import json
from pathlib import Path

import pytest

from harness.fixtures import make_snak as sn, make_statement as st, make_ref
from harness.scribunto import ScribuntoEnv, WikibaseStore
from harness.wikidata_utdrag import load_utdrag
from tools.recipes import recipes

DATA = Path(__file__).parent / "data"


@pytest.fixture(scope="module")
def examples():
    return {path.stem: (method, args) for path, _, method, args in recipes()}


def render(env, args, method="tabell", **params):
    return env.invoke("Modul:WikidataOppskrift", method, args=args, parent_args=params)


@pytest.mark.parametrize("day,expected", [
    ("2005-02-01", "2003"), ("2016-08-01", None), ("2021-08-27", "27. august 2021"),
    ("2022-11-22", "22. november 2022"), ("2022-11-23", None),
])
def test_two_spells_at_the_same_club(examples, day, expected):
    method, args = examples["Lagspillere"]
    env = ScribuntoEnv(store=load_utdrag(DATA / "lagperioder.json"))
    out = render(env, args, method, qid="Q18656", elementer="Q11571", dato=day)
    if expected:
        assert expected in out and out.count("Cristiano Ronaldo") == 1
    else:
        assert out == "Ingen treff."
    assert not env.warnings
    refs = [body for tag, body, _ in env.strip_markers.values() if tag == "ref"]
    if day.startswith(("2021", "2022")) and expected:
        assert len(refs) == 1 and "manutd.com" in refs[0]
    else:
        assert not refs


def test_two_periods_independent_of_index_duplicates(examples):
    method, args = examples["Innehavere_av_verv"]
    row = "{{Wikidataindeks/rad|gruppe=Q2334076|antall=1|liste=Q57665@P39}}"
    env = ScribuntoEnv(store=load_utdrag(DATA / "oslo_stoltenberg.json"), pages={"A": row, "B": row})
    params = dict(qid="Q2334076", data="A,B", fra="2000-01-01", til="2014-01-01")
    out = render(env, args, method, **params)
    assert out.count("Jens Stoltenberg") == 2
    assert out.index("19. oktober 2001") < out.index("17. oktober 2005")
    assert out.count("UNIQ--ref") == 2 and not env.warnings
    assert render(env, dict(args, rad="element"), **params) == "Ingen treff."
    assert "Flere utsagn" in env.warnings[-1]


def test_existing_bibliography_as_a_list(examples):
    method, args = examples["Verk_i_punktliste"]
    store = WikibaseStore(entities=json.loads((DATA / "collections.json").read_text()))
    env = ScribuntoEnv(store=store, pages={"A": "{{Wikidataindeks/rad|gruppe=Q36661|liste=Q669694@P50}}"})
    out = render(env, args, method, qid="Q36661", data="A")
    assert out.startswith("* ") and "Et dukkehjem" in out and "1879" in out and "<table" not in out


BASE = dict(grunnlag="samling", relasjon="P54", tidsregel="på_dato", kolonne1="navn",
            kolonne2="nummer", kvalifikator2="P1618", format2="tekst", kolonne3="kilder")


def membership(number, start="2018-01-01", end="2018-12-31", target="Q1", rank="normal", source=True):
    quals = {"P1618": sn("P1618", "string", number)}
    for pid, value in (("P580", start), ("P582", end)):
        if value is not None:
            quals[pid] = sn(pid, "time", value) if isinstance(value, str) else value
    refs = [make_ref({"P854": sn("P854", "url", "https://example.org/" + number)})] if source else []
    return st("P54", "wikibase-item", target, qualifiers=quals, rank=rank, references=refs)


def environment(rows, **kwargs):
    store = WikibaseStore(current_qid="Q1")
    store.add_entity("Q2", labels={"nb": "Ada"}, claims={"P54": rows})
    return ScribuntoEnv(store=store, **kwargs)


@pytest.mark.parametrize("method", ["tabell", "forHver"])
def test_manual_and_index_candidates_scoped_to_group_and_same_statement(method):
    row = ("{{Wikidataindeks/rad|gruppe=Q1|liste=Q2@P54 Q3@P54 Q4@P39}}"
           "{{Wikidataindeks/rad|gruppe=Q7|liste=Q4@P54}}")
    env = environment([membership("9"), membership("2", "2026-01-01", "2026-12-31", rank="preferred"),
                       membership("6", target="Q7"), membership("3", rank="deprecated")], pages={"A": row})
    for i in range(3, 6):
        env.store.add_entity(f"Q{i}", labels={"nb": f"Name{i}"}, claims={"P54": [membership(str(i), source=False)]})
    params = dict(data="A", elementer="Q2, Q5 Q5", utelat="Q3", dato="2018-06-01")
    out = render(env, BASE, method, **params)
    assert out.count("Ada") == out.count("Name5") == 1
    assert "Name3" not in out and "Name4" not in out
    assert "9" in out and not env.warnings
    refs = [body for tag, body, _ in env.strip_markers.values() if tag == "ref"]
    assert len(refs) == 1 and "example.org/9" in refs[0]
    strict = render(env, BASE, method, **params, kun_kildebelagt="ja")
    assert "Ada" in strict and "Name5" not in strict


def test_row_template_only_runs_for_verified_rows_and_uses_recipe_name():
    env = environment([membership("9"), membership("8", target="Q7")],
                      template_expander=lambda name, args: args["navn"] + " (" + args["nummer"] + ")")
    out = render(env, dict(BASE, mal="Spillerrad"), "forHver", dato="2018-06-01",
                 elementer="Q2", mal="Annen mal")
    assert out == "Ada (9)"
    [(name, args)] = env.expand_template_calls
    assert name == "Spillerrad" and args["qid"] == "Q2" and "UNIQ--ref" in args["kilder"]


@pytest.mark.parametrize("end", [
    None, sn("P582", "time", snaktype="somevalue"), sn("P582", "time", snaktype="novalue"),
    sn("P582", "time", "2018", precision=9), sn("P582", "time", "2018-06", precision=10),
    "2018-02-29", "2017-01-01", [sn("P582", "time", "2018-06-03"), sn("P582", "time", "2018-06-25")],
])
def test_unknown_or_inconsistent_interval_does_not_produce_a_reference(end):
    env = environment([membership("9", end=end)])
    assert render(env, BASE, elementer="Q2", dato="2018-06-02") == "Ingen treff."
    assert env.warnings and not env.strip_markers


def test_other_calendar_and_uncertainty_are_not_silently_treated_as_exact():
    for field, value in [("calendarmodel", "http://www.wikidata.org/entity/Q1985786"), ("after", 2)]:
        end = sn("P582", "time", "2018-12-31")
        end["datavalue"]["value"][field] = value
        env = environment([membership("9", end=end)])
        assert render(env, BASE, elementer="Q2", dato="2018-06-02") == "Ingen treff."
        assert env.warnings


@pytest.mark.parametrize("rule,match", [("overlapper", True), ("i_periode", False)])
def test_overlap_vs_full_period(rule, match):
    env = environment([membership("9")])
    out = render(env, dict(BASE, tidsregel=rule), elementer="Q2", fra="2018-12-31", til="2019-01-03")
    assert ("Ada" in out) is match


@pytest.mark.parametrize("rule,expected", [
    ("før", [2016, 2017]), ("etter", [2019]), ("hendelse_på", [2018]), ("siste_før", [2018]),
])
def test_point_in_time_rules(rule, expected):
    rows = [st("P54", "wikibase-item", "Q1", qualifiers={"P585": sn("P585", "time", f"{y}-06-01")})
            for y in [2017, 2016, 2019, 2018]]
    env = environment(rows)
    args = dict(grunnlag="samling", relasjon="P54", tidsregel=rule, kolonne1="tidspunkt", sorter="tidspunkt")
    out = render(env, args, "forHver", elementer="Q2", dato="2018-06-01")
    assert out.splitlines() == [f"* 1. juni {year}" for year in expected]


@pytest.mark.parametrize("args,params", [
    ({"relasjon": "Q1"}, {}), ({"tidsregel": "senest"}, {}), ({"rad": "ukjent"}, {}),
    ({"kolonne2": "klubb", "kvalifikator2": "Q1"}, {}), ({"kolonne4": "befolkning"}, {}),
    ({"mal": "Modul:Noe"}, {}), ({}, {"dato": "2018-02-29"}), ({}, {"dato": ""}),
    ({}, {"elementer": "Q2 feil"}), ({}, {"utelat": "P3"}),
    ({"tidsregel": "overlapper"}, {"dato": "", "fra": "2018-01-01", "til": "2017-01-01"}),
])
def test_bad_input_never_silently_expands_scope(args, params):
    env = environment([membership("9")])
    out = render(env, {**BASE, **args}, "forHver", **{"elementer": "Q2", "dato": "2018-06-01", **params})
    assert 'class="error"' in out and not env.strip_markers and not env.expand_template_calls


def test_dated_index_and_template_data():
    env = environment([membership("9")], pages={"A": "{{Wikidataindeks/rad|gruppe=Q1|dato=2018-06-01|liste=Q2@P54}}"})
    assert "annen dato" in render(env, BASE, data="A", dato="2018-06-02")
    assert "Ada" in render(env, BASE, data="A", dato="2018-06-01")
    out = render(env, dict(BASE, visning="templatedata"))
    data = json.loads(html.unescape(out).split("<templatedata>")[1].split("</templatedata>")[0])
    assert data["params"]["dato"]["required"] and "elementer" in data["params"]


def test_dated_index_is_not_a_history_or_a_complete_set_of_earlier_events():
    env = environment([membership("9")], pages={"A": "{{Wikidataindeks/rad|gruppe=Q1|dato=2018-06-01|liste=Q2@P54}}"})
    assert "annen dato" in render(env, dict(BASE, tidsregel="før"), data="A", dato="2018-06-01")
    assert "annen dato" in render(env, dict(BASE, tidsregel="overlapper"), data="A", fra="2017-01-01", til="2019-01-01")


def test_empty_dated_index_and_missing_page_are_distinct():
    env = environment([], pages={"A": "{{Wikidataindeks/rad|gruppe=Q1|dato=2018-06-01|antall=0|liste=}}"})
    assert render(env, BASE, data="A", dato="2018-06-01") == "Ingen treff."
    assert "fant ikke datasiden" in render(env, BASE, data="B", dato="2018-06-01")


def test_latest_measurement_never_uses_future_or_undated_claim():
    args = dict(grunnlag="samling", relasjon="P54", tidsregel="siste_før", kolonne1="tidspunkt")
    rows = [st("P54", "wikibase-item", "Q1", qualifiers={"P585": sn("P585", "time", f"{y}-06-01")})
            for y in [2017, 2016, 2019]]
    env = environment(rows)
    assert "2017" in render(env, args, elementer="Q2", dato="2018-01-01")
    env = environment(rows + [membership("4")])
    assert render(env, args, elementer="Q2", dato="2018-01-01") == "Ingen treff."
    assert env.warnings
