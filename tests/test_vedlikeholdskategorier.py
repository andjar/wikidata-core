"""One switch («vedlikehold» in i18n.json) turns all maintenance categories on or off together."""

from __future__ import annotations

import json
from pathlib import Path

import pytest

from harness.fixtures import make_statement as st
from harness.scribunto import ScribuntoEnv, WikibaseStore
from harness.wikidata_utdrag import load_utdrag

ROOT = Path(__file__).parents[1]
I18N_PAGE = "Modul:WikidataKjerne/data/i18n.json"
I18N = json.loads((ROOT / "wiki/Modul/WikidataKjerne/data/i18n.json").read_text(encoding="utf-8"))
DATA = Path(__file__).parent / "data"
DAY = "2021-12-01"


def switch(env, on):
    """Serve a copy of i18n.json with the maintenance rule set, before any module reads it."""
    data = json.loads(json.dumps(I18N))
    data["automatiskeKategorier"]["vedlikehold"] = on
    env.json_cache[I18N_PAGE] = env.to_lua(data)
    return env


def categories(out):
    return [part.split("]]")[0] for part in out.split("[[Kategori:")[1:]]


def test_rule_is_on_by_default():
    assert I18N["automatiskeKategorier"]["vedlikehold"] is True


@pytest.mark.parametrize("on", [True, False])
def test_infobox_maintenance_categories_follow_the_switch_but_content_categories_do_not(on):
    store = WikibaseStore(current_qid="Q1")
    store.add_entity("Q1", labels={"nb": "Ada"}, claims={
        "P31": [st("P31", "wikibase-item", "Q5")],
        "P569": [st("P569", "time", "+1959-03-16T00:00:00Z")],
    })
    env = switch(ScribuntoEnv(store=store), on)
    out = env.invoke("Modul:Infoboks/motor", "vis", args={"1": "biografi"},
                     parent_args={"feilstavet": "x", "yrke": "uten"})
    cats = categories(out)
    assert "Fødsler i 1959" in cats and "Levende personer" in cats
    maintenance = [kjent for kjent in ("Artikler hvor parameter spesifisert som uten",) if kjent in cats]
    unknown = [c for c in cats if c.startswith(I18N["kategorier"]["ukjentParameter"].split("$1")[0])]
    assert bool(maintenance) is on and bool(unknown) is on
    # The preview warning about the unknown parameter stays either way.
    assert any("feilstavet" in w for w in env.warnings)


@pytest.mark.parametrize("on", [True, False])
def test_date_page_index_error_category_follows_the_switch_but_the_year_does_not(on):
    store = WikibaseStore(entities=json.loads((DATA / "dates.json").read_text()))
    env = switch(ScribuntoEnv(store=store, pages={"Mal:Wikidataindeks/v1/dato/A": "ingen rader"}), on)
    out = env.invoke("Modul:Datoside", "side", parent_args=dict(dato=DAY, data="A"))
    assert 'class="error"' in out
    cats = categories(out)
    assert "2021|12-01" in cats and "Datosider|2021-12-01" in cats
    assert (I18N["kategorier"]["indeksFeil"] in cats) is on


@pytest.mark.parametrize("on", [True, False])
def test_table_index_error_category_follows_the_switch(on):
    env = switch(ScribuntoEnv(store=load_utdrag(DATA / "lagperioder.json"), pages={"A": "ingen rader"}), on)
    out = env.invoke("Modul:WikidataOppskrift", "tabell",
                     args=dict(grunnlag="samling", relasjon="P54", tidsregel="på_dato", kolonne1="navn"),
                     parent_args=dict(qid="Q18656", data="A", dato=DAY))
    assert (I18N["kategorier"]["indeksFeil"] in categories(out)) is on


def test_no_maintenance_category_name_is_typed_into_lua():
    names = [I18N["kategorier"][k] for k in ("indeksFeil", "indeksUtdatert", "ordforerlisteMangler")]
    for path in (ROOT / "wiki/Modul").rglob("*.lua"):
        text = path.read_text(encoding="utf-8")
        for name in names:
            assert name not in text, (path.name, name)
