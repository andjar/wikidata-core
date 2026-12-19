"""A change of input or presentation must preserve the selected evidence."""
import pytest

from harness.fixtures import make_ref, make_snak, make_statement
from harness.indeks import events
from harness.scribunto import ScribuntoEnv, WikibaseStore


def claim(pid, target, sourced=False, qualifiers=None):
    ref = make_ref({"P854": make_snak("P854", "url", "https://example.org/" + target)})
    return make_statement(pid, "wikibase-item", target, qualifiers=qualifiers,
                          statement_id="Q2$" + ("B" if sourced else "A") + pid,
                          references=[ref] if sourced else [])


def render(store, method, settings, params, pages=None):
    env = ScribuntoEnv(store=store, pages=pages or {})
    text = env.invoke("Modul:WikidataOppskrift", method, args=settings, parent_args=params)
    assert 'class="error"' not in text, text
    return text, [body for tag, body, _ in env.strip_markers.values() if tag == "ref"]


@pytest.mark.parametrize("method", ["infoboks", "tabell", "forHver"])
@pytest.mark.parametrize("reverse", [False, True])
def test_raw_property_selects_the_same_architect_and_citation(method, reverse):
    store = WikibaseStore(current_qid="Q2")
    architects = [claim("P84", "Q3"), claim("P84", "Q4", True)]
    store.add_entity("Q2", labels={"nb": "House"}, claims={
        "P131": [claim("P131", "Q1", True)], "P84": architects[::-1] if reverse else architects,
    })
    store.add_entity("Q3", labels={"nb": "Architect A"})
    store.add_entity("Q4", labels={"nb": "Architect B"})
    if method == "infoboks":
        recipe = dict(grunnlag="tom", felt1="P84", format1="lenke")
        params = {}
    else:
        recipe = dict(grunnlag="samling", relasjon="P131", kolonne1="P84", format1="lenke")
        params = dict(qid="Q1", elementer="Q2")
    text, refs = render(store, method, recipe, params)
    assert "Architect B" in text and "Architect A" not in text
    assert any("example.org/Q4" in ref for ref in refs)
    recipe["felt1" if method == "infoboks" else "kolonne1"] = "arkitekt"
    both, _ = render(store, method, recipe, params)
    assert "Architect A" in both and "Architect B" in both


@pytest.mark.parametrize("reverse", [False, True])
@pytest.mark.parametrize("method", ["tabell", "forHver"])
def test_one_work_retains_evidence_and_honors_exclusions(method, reverse):
    store = WikibaseStore(current_qid="Q1")
    claims = [claim("P50", "Q1"), claim("P50", "Q1", True)]
    store.add_entity("Q2", labels={"nb": "Work"}, claims={"P50": claims[::-1] if reverse else claims})
    recipe = dict(grunnlag="bibliografi", kolonne1="tittel", kolonne2="kilder")
    page = "{{Wikidataindeks/v1|type=relasjon|gruppe=Q1|egenskap=P50|antall=1|nokler=1|liste=Q2@P50}}"
    for params in [dict(data="A"), dict(elementer="Q2"), dict(data="A", elementer="Q2")]:
        text, refs = render(store, method, recipe, params, {"A": page})
        assert text.count("Work") == len(refs) == 1 and "example.org/Q1" in refs[0]
        for skip in [dict(utelat="Q2"), dict(utelat_hendelse="Q2@P50")]:
            assert render(store, method, recipe, {**params, **skip}, {"A": page}) == ("Ingen treff.", [])


def test_invalid_article_input_is_not_an_index_failure():
    env = ScribuntoEnv(store=WikibaseStore(current_qid="Q1"))
    for base in ["samling", "bibliografi", "utgivelser", "bygninger"]:
        recipe = dict(grunnlag=base)
        if base == "samling":
            recipe["relasjon"] = "P50"
        for args in [dict(elementer="oops"), dict(elementer="Q2", utelat="oops"), dict(dato="2024-01-01")]:
            out = env.invoke("Modul:WikidataOppskrift", "tabell", args=recipe, parent_args=args)
            assert 'class="error"' in out and "Wikidataindekser med feil" not in out


@pytest.mark.parametrize("schema,active", [("biografi", False), ("bok", False), ("person_med_verv", True)])
def test_numbered_parameters_only_recognized_by_an_active_office_block(schema, active):
    env = ScribuntoEnv()
    params = dict(verv6="Mayor", fra6="1999", til7="2004", wikidata="nei")
    if schema == "bok":
        out = env.invoke("Modul:WikidataOppskrift", "infoboks", args={"grunnlag": schema}, parent_args=params)
    else:
        out = env.invoke("Modul:Infoboks/motor", "vis", args={1: schema}, parent_args=params)
    assert ("Mayor" in out and "1999" in out) == active
    for key in ["verv6", "fra6"]:
        assert any(key in w for w in env.warnings) != active
    assert any("til7" in w for w in env.warnings)


@pytest.mark.parametrize("connection,departure", [("P1365", True), ("P1366", True), (None, True), ("P1365", False)])
def test_date_view_only_joins_a_documented_handover(connection, departure):
    day = "2020-01-01"
    store = WikibaseStore()
    for person, date, link, other in [("Q1", "P580", "P1365", "Q2"), ("Q2", "P582", "P1366", "Q1")]:
        q = {date: make_snak(date, "time", day)}
        if connection == link:
            q[link] = make_snak(link, "wikibase-item", other)
        ref = make_ref({"P854": make_snak("P854", "url", "https://example.org/" + person)})
        st = make_statement("P39", "wikibase-item", "Q3", qualifiers=q,
                            statement_id=person + "$office", references=[ref])
        store.add_entity(person, labels={"nb": "Ada" if person == "Q1" else "Brit"}, claims={"P39": [st]})
    store.add_entity("Q3", labels={"nb": "ordfører"})
    row = events(day, "Q1@P39:P580 Q2@P39:P582" if departure else "Q1@P39:P580")
    env = ScribuntoEnv(store=store, pages={"Mal:A": row})
    out = env.invoke("Modul:Datoside", "side", parent_args=dict(dato=day, data="Mal:A", kun_kildebelagt="ja"))
    if connection:
        assert "Ada tok over for Brit som ordfører" in out and "fratrådte" not in out
    else:
        assert "tok over for" not in out and "tiltrådte" in out and "fratrådte" in out
    refs = [body for tag, body, _ in env.strip_markers.values() if tag == "ref"]
    expected = ["Q1", "Q2"] if departure else ["Q1"]
    assert len(refs) == len(expected) and all(any(q in r for r in refs) for q in expected)
