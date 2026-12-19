"""Trace the selected Wikidata statements, independently of rendering."""
import json
from pathlib import Path

from harness.fixtures import make_snak as sn, make_statement as st, make_ref
from harness.indeks import relation
from harness.scribunto import ScribuntoEnv, WikibaseStore


def test_same_author_statement_from_four_inputs():
    entities = json.loads((Path(__file__).parent / "data/collections.json").read_text())
    author = entities["Q669694"]["claims"]["P50"][0]["id"]
    index = relation("Q36661", "P50", "Q669694")
    for method, recipe, params, page in [
        ("infoboks", {"grunnlag": "bok", "felt1": "forfatter"}, {}, "Q669694"),
        ("vis", {}, {"qid": "Q669694", "felt": "forfatter"}, "Q585"),
        ("tabell", {"grunnlag": "samling", "relasjon": "P50"}, {"elementer": "Q669694"}, "Q36661"),
        ("forHver", {"grunnlag": "samling", "relasjon": "P50"}, {"data": "A"}, "Q36661"),
    ]:
        env = ScribuntoEnv(store=WikibaseStore(current_qid=page, entities=entities), pages={"A": index})
        env.lua.execute("""
            local u = require('Modul:WikidataKjerne/utvalg')
            local select = u.treff
            trace = {}
            u.treff = function(...)
                local facts, warnings = select(...)
                for _, f in ipairs(facts) do
                    if f.egenskap == 'P50' then table.insert(trace, f) end
                end
                return facts, warnings
            end
        """)
        mod = "Wikidatatekst" if method == "vis" else "WikidataOppskrift"
        out = env.invoke("Modul:" + mod, method, args=recipe, parent_args=params)
        fact, = env.lua.globals().trace.values()
        assert fact.utsagn.id == author and fact.element == "Q669694"
        assert fact.verdi.id == "Q36661" and "Ibsen" in out and not env.warnings


def test_event_path_matches_second_date_and_preserves_both_roles():
    dates = [sn("P580", "time", day) for day in ["2000-01-01", "2001-02-03", "2001-02-03"]]
    store = WikibaseStore()
    store.add_entity("Q1", claims={"P39": [
        st("P39", "wikibase-item", role, statement_id=role, qualifiers={"P580": dates})
        for role in ["Q2", "Q3"]]})
    env = ScribuntoEnv(store=store)
    select = env.lua.globals().require("Modul:WikidataKjerne/utvalg").treff
    candidate = env.lua.globals().require("Modul:WikidataKjerne/indeks").nokkel("Q1@P39:P580")
    spec = env.to_lua(dict(property="P39", rang="alle", velg="alle"))
    for exclude, expected in [({}, ["Q2", "Q3"]), ({"Q2": True}, ["Q3"]), ({"Q1@P39:P580": True}, [])]:
        facts, count = select(candidate, spec, env.to_lua(dict(dag=20010203, utelat=exclude)))
        assert count == 0 and [f.verdi.id for f in facts.values()] == expected
        assert all(f.tidspunkt.time.startswith("+2001-02-03") for f in facts.values())


def test_last_sourced_measurement_skips_later_unsourced_values():
    store = WikibaseStore()
    ref = make_ref({"P854": sn("P854", "url", "https://example.org/source")})
    store.add_entity("Q1", claims={"P54": [
        st("P54", "wikibase-item", "Q2", qualifiers={"P585": sn("P585", "time", day)},
           references=[ref] if day.startswith("2000") else [])
        for day in ["2000-01-01", "2001-01-01"]]})
    env = ScribuntoEnv(store=store)
    out = env.invoke("Modul:WikidataOppskrift", "forHver", args={
        "grunnlag": "samling", "relasjon": "P54", "kolonne1": "tidspunkt", "tidsregel": "siste_før",
    }, parent_args=dict(elementer="Q1", qid="Q2", dato="2002-01-01", kun_kildebelagt="ja"))
    assert "2000" in out and "2001" not in out


def test_event_calendar_and_precision_apply_to_values_and_qualifiers():
    env = ScribuntoEnv()
    time = env.lua.globals().require("Modul:WikidataKjerne/tidsutvalg")
    for changes, expected in [({}, True), ({"precision": 10}, None),
                              ({"calendarmodel": "http://www.wikidata.org/entity/Q1985786"}, None)]:
        date = sn("P580", "time", "2021-12-01")
        date["datavalue"]["value"].update(changes)
        for key, statement in [(None, dict(mainsnak=date)),
                               ("P580", st("P39", "wikibase-item", "Q2", qualifiers={"P580": date}))]:
            result = time.hendelse(env.to_lua(statement), key, 20211201)
            assert (result[0] if isinstance(result, tuple) else result) is expected
