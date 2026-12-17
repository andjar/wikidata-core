"""Shared selection, provenance, strict source handling and multi-subject citations."""
import pytest

from harness.fixtures import make_ref, make_snak, make_statement
from harness.scribunto import ScribuntoEnv, WikibaseStore


def source():
    return make_ref({"P854": make_snak("P854", "url", "https://example.org/source")})


def test_total_never_silently_falls_back_to_a_part():
    store = WikibaseStore(current_qid="Q1")
    part = make_statement("P1082", "quantity", 321, references=[source()],
                          qualifiers={"P518": make_snak("P518", "wikibase-item", "Q2")})
    store.add_entity("Q1", claims={"P1082": [part]})
    env = ScribuntoEnv(store=store)
    for mod, name in [("Befolkning", None), ("Infoboks/motor", "norsk_kommune"), ("Tabell/motor", "befolkning")]:
        assert "321" not in env.invoke("Modul:" + mod, "vis", args={"1": name})
    assert "ukjent" in env.invoke("Modul:Befolkning", "vis", parent_args={"fallback": "ukjent"})


def test_comparison_and_source_status():
    store = WikibaseStore(current_qid="Q1")
    store.add_entity("Q1", claims={
        "P2048": [make_statement("P2048", "quantity", 2, unit="http://www.wikidata.org/entity/" + q,
                                 references=[source()]) for q in ["Q11573", "Q174728"]],
        "P2046": [make_statement("P2046", "quantity", 5, references=[source()])],
    })
    env = ScribuntoEnv(store=store)
    core = env.lua.globals().require("Modul:WikidataKjerne")
    assert core.hentSisteMedDato("Q1", "P2048", "P585").harKonflikt
    opt = env.to_lua({"medRef": False, "krevKilde": False})
    assert core.hentSisteMedDato("Q1", "P2046", "P585", opt).kildeStatus == "ikke_vurdert"
    assert core.hentSisteMedDato("Q1", "P2046", "P585").kildeStatus == "ok"


@pytest.mark.parametrize("order", [("Anna", "Bjørn"), ("Bjørn", "Anna")])
def test_subject_follows_row(order):
    store = WikibaseStore(current_qid="Q1")
    env = ScribuntoEnv(store=store)
    k = env.lua.globals().require("Modul:WikidataKjerne/kilde")
    ctx = k.nyKontekst("Q1")
    frame = env._make_frame()
    for i, name in enumerate(order, 2):
        q = f"Q{i}"
        store.add_entity(q, labels={"nb": name})
        ref = make_ref({"P4342": make_snak("P4342", "external-id", q)})
        stmt = env.to_lua(make_statement("P39", "wikibase-item", "Q4", references=[ref]))
        opt = env.to_lua({"qid": q, "pid": "P39"})
        opt.kontekst = ctx
        marker, _ = k.lagRefTagger(frame, stmt, opt)
        assert name in env.strip_markers[marker][1]
        again, _ = k.lagRefTagger(frame, stmt, opt)
        assert not env.strip_markers[again][1]


def test_strict_even_if_hidden_footnote_and_media():
    store = WikibaseStore(current_qid="Q1")
    store.add_entity("Q1", claims={
        "P18": [make_statement("P18", "commonsMedia", "Unverified.jpg")],
        "P856": [make_statement("P856", "url", "https://example.org/unsourced")],
        "P109": [make_statement("P109", "commonsMedia", "Signature.svg")],
    })
    env = ScribuntoEnv(store=store)
    def render(**kwargs):
        return env.invoke("Modul:Infoboks/motor", "vis", args={"1": "biografi"}, parent_args=kwargs)
    normal = render()
    strict = render(kun_kildebelagt="ja")
    for text in ["Unverified.jpg", "example.org/unsourced", "Signature.svg"]:
        assert text in normal and text not in strict
    assert "Local.jpg" in render(kun_kildebelagt="ja", bilde="Local.jpg")
