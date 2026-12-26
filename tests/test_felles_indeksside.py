"""One shared data page can hold every office of a class, like Mal:Ordførerliste/data."""
from pathlib import Path

import pytest

from harness.fixtures import make_statement as st
from harness.indeks import relation
from harness.scribunto import ScribuntoEnv
from harness.wikidata_utdrag import load_utdrag
from tools.recipes import recipes

DATA = Path(__file__).parent / "data"
ROOT = Path(__file__).resolve().parents[1]
OFFICE, CLASS, OTHER = "Q2334076", "Q87008012", "Q65588825"
CLASS_PAGE = f"Mal:Wikidataindeks/v1/P39/klasse/{CLASS}"
DATED_PAGE = f"Mal:Wikidataindeks/v1/P39/{OFFICE}/2000-01-01/2014-01-01"
PERIOD = dict(fra="2000-01-01", til="2014-01-01")


@pytest.fixture(scope="module")
def recipe():
    return next((m, a) for p, _, m, a in recipes() if p.stem == "Innehavere_av_verv")


def environment(pages, office_class=CLASS):
    store = load_utdrag(DATA / "oslo_stoltenberg.json")
    store.entities.setdefault(OFFICE, {"id": OFFICE, "labels": {}, "claims": {}, "sitelinks": {}})
    store.entities[OFFICE]["claims"]["P31"] = [st("P31", "wikibase-item", office_class)]
    return ScribuntoEnv(store=store, pages=pages)


def shared(*groups):
    return "\n".join(relation(group, "P39", items) for group, items in groups)


def render(env, recipe, **params):
    method, args = recipe
    return env.invoke("Modul:WikidataOppskrift", method, args=args, parent_args=dict(qid=OFFICE, **params))


def test_class_page_serves_a_period_without_data_parameter(recipe):
    env = environment({CLASS_PAGE: shared((OTHER, ""), (OFFICE, "Q57665"))})
    out = render(env, recipe, **PERIOD)
    assert out.count("Jens Stoltenberg") == 2 and not env.warnings


def test_class_page_serves_all_periods_when_dates_are_left_out(recipe):
    env = environment({CLASS_PAGE: shared((OFFICE, "Q57665"))})
    everything = render(env, recipe)
    assert 'class="error"' not in everything and not env.warnings
    assert everything.count("Jens Stoltenberg") >= render(env, recipe, **PERIOD).count("Jens Stoltenberg") >= 2


def test_explicit_data_parameter_also_accepts_the_shared_page(recipe):
    env = environment({"Mal:Felles": shared((OFFICE, "Q57665"))}, office_class="Q5")
    assert render(env, recipe, data="Mal:Felles").count("Jens Stoltenberg") >= 2


def test_class_page_takes_precedence_over_undated_single_page(recipe):
    single = f"Mal:Wikidataindeks/v1/P39/{OFFICE}"
    env = environment({CLASS_PAGE: shared((OFFICE, "Q57665")), single: shared((OFFICE, ""))})
    assert render(env, recipe, **PERIOD).count("Jens Stoltenberg") == 2


def test_dated_page_cannot_stand_in_for_all_periods(recipe):
    env = environment({"Mal:Datert": relation(OFFICE, "P39", "Q57665", tidsregel="overlapper", **PERIOD)})
    assert 'class="error"' in render(env, recipe, data="Mal:Datert")


def test_office_missing_from_the_class_page_is_reported(recipe):
    env = environment({CLASS_PAGE: shared((OTHER, "Q57665"))})
    out = render(env, recipe, **PERIOD)
    assert 'class="error"' in out and "mangler ønsket gruppe" in out


def test_no_page_found_names_the_undated_page(recipe):
    out = render(environment({}), recipe, **PERIOD)
    assert CLASS_PAGE in out


def test_dates_are_still_required_unless_the_recipe_allows_it(recipe):
    method, args = recipe
    strict = {k: v for k, v in args.items() if k != "valgfri_tid"}
    env = environment({CLASS_PAGE: shared((OFFICE, "Q57665"))})
    assert "Oppgi fra og til" in render(env, (method, strict))


@pytest.mark.parametrize("change", [{"valgfri_tid": "kanskje"}, {"valgfri_tid": "ja", "tidsregel": None}])
def test_optional_dates_setting_is_validated(recipe, change):
    method, args = recipe
    args = {k: v for k, v in {**args, **change}.items() if v is not None}
    env = environment({CLASS_PAGE: shared((OFFICE, "Q57665"))})
    assert 'class="error"' in render(env, (method, args))


def test_template_data_marks_dates_as_optional(recipe):
    method, args = recipe
    text = (ROOT / "wiki" / "Mal" / "Innehavere_av_verv.wikitext").read_text(encoding="utf-8")
    assert "La stå tom for å vise alle perioder." in text and '"required": true' not in text.split('"fra"')[1].split("}")[0]


def test_shipped_class_query_writes_undated_rows():
    wrapper = (ROOT / "wiki" / "Mal" / "Wikidataindeks_v1_P39_klasse.wikitext").read_text(encoding="utf-8")
    query = (ROOT / "wiki" / "Mal" / "Wikidataindeks_v1_P39_klasse_sporring.wikitext").read_text(encoding="utf-8")
    columns = wrapper.split("|columns=")[1].split("\n")[0]
    assert columns == "?gruppe:gruppe,?type:type,?egenskap:egenskap,?antall:antall,?liste:liste"
    assert "{{Wikidataindeks/v1/P39/klasse/spørring}}" in wrapper
    assert "wd:{{{1|{{SUBPAGENAME}}}}}" in query and "P580" not in query and "P582" not in query
