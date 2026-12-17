import json
from pathlib import Path

import pytest

from harness.fixtures import make_statement as st, make_snak, make_ref
from harness.scribunto import ScribuntoEnv, WikibaseStore, to_lua


@pytest.mark.parametrize("lang,site,month,number", [
    ("en", "enwiki", "1 May 2000", "12,345.70"),
    ("nn", "nnwiki", "1. mai 2000", "12\xa0345,70"),
    ("nb", "nowiki", "1. mai 2000", "12\xa0345,70"),
])
def test_site_and_language(lang, site, month, number):
    store = WikibaseStore()
    store.add_entity("Q1", labels={"en": "Book", "nn": "Boka", "nb": "Boken"},
                     sitelinks={"enwiki": "Book", "nnwiki": "Boka", "nowiki": "Boken"})
    env = ScribuntoEnv(store=store, content_language=lang)
    k = env.lua.globals().require("Modul:WikidataKjerne")
    date = env.lua.globals().require("Modul:WikidataKjerne/dato")
    assert k.hentLenke("Q1") == "[[" + store.get_sitelink("Q1", site) + "]]"
    assert k.formaterTall("+12345.70") == number
    assert date.formaterTid(to_lua(env.lua, make_snak("P1", "time", "+2000-05-01")["datavalue"]["value"])) == month


def test_migration_routes_before_render_and_preserves_arguments():
    env = ScribuntoEnv(template_expander=lambda title, args: "gammel")
    args = dict(gammel="Kopi", skjema="biografi", tillatt="navn,altkart")
    call = lambda parent: env.invoke("Modul:WikidataMigrering", "vis", args=args, parent_args=parent)
    assert call({"navn": "Ada"}) == "gammel"
    args["aktiv"] = "ja"
    original = {"navn": "Ada", "altkart": "Kart", "annet": "", 1: "  A  "}
    assert call(original) == "gammel"
    assert env.expand_template_calls[-1] == ("Kopi", {"navn": "Ada", "altkart": "Kart", "annet": "", "1": "  A  "})
    assert call({"altkart": "Kart"}) == "gammel"
    assert call({"bilde": "lokal.png"}) == "gammel"
    assert not env.strip_markers
    assert "Ada" in call({"navn": "Ada"})
    args["skjema"] = "ukjent"
    assert call({}) == "gammel"


def test_live_pilot_unknown_parameters_always_fall_back():
    rows = json.loads((Path(__file__).parents[1] / "reports/parameter-audit.json").read_text())
    env = ScribuntoEnv(template_expander=lambda title, args: "gammel")
    for row in rows:
        if not row.get("unknown"):
            continue
        out = env.invoke("Modul:WikidataMigrering", "vis",
                         args=dict(gammel="Kopi", aktiv="ja", skjema=row["proposed"], tillatt="navn,bilde"),
                         parent_args={name: "test" for name in row["unknown"]})
        assert out == "gammel" and not env.strip_markers


def test_explain_selection_no_citations():
    store = WikibaseStore(current_qid="Q1")
    ref = make_ref({"P854": make_snak("P854", "url", "https://example.org/source")})
    store.add_entity("Q1", claims={"P1082": [
        st("P1082", "quantity", i, statement_id=f"Q1-{i}", references=[ref] if i < 2 else [],
           qualifiers={"P585": make_snak("P585", "time", f"+202{i}-01-01")})
        for i in [1, 2]]})
    env = ScribuntoEnv(store=store)
    out = env.invoke("Modul:WikidataKjerne", "forklar", args={"felt": "befolkning"})
    assert "Q1-1 – valgt" in out and "Q1-2 – mangler godkjent kilde" in out
    assert not env.strip_markers


def test_inline_strict_even_if_references_hidden_and_local_wins():
    store = WikibaseStore(current_qid="Q1")
    store.add_entity("Q1", claims={"P84": [st("P84", "wikibase-item", "Q2")]})
    store.add_entity("Q2", labels={"nb": "Ada"})
    env = ScribuntoEnv(store=store)
    args = {"felt": "arkitekt", "reserve": "ukjent", "referanser": "nei"}
    assert env.invoke("Modul:Wikidatatekst", "vis", parent_args=args) == "Ada"
    args["kun_kildebelagt"] = "ja"
    assert env.invoke("Modul:Wikidatatekst", "vis", parent_args=args) == "ukjent"
    args["verdi"] = "Ola"
    assert env.invoke("Modul:Wikidatatekst", "vis", parent_args=args) == "Ola"
    assert not env.strip_markers
