"""Regressions found when reviewing the pilot against the merged main branch."""
import pytest

from harness.fixtures import make_ref, make_snak as sn, make_statement as st
from harness.scribunto import ScribuntoEnv, WikibaseStore


def item(pid, qid, **kwargs):
    return st(pid, "wikibase-item", qid, **kwargs)


def web(url="https://example.org/catalogue"):
    return make_ref({"P854": sn("P854", "url", url)})


def box(env, **params):
    return env.invoke("Modul:WikidataOppskrift", "infoboks", args={"grunnlag": "bygning"}, parent_args=params)


def test_strict_override_must_not_disclose_rejected_claim_in_tooltip():
    store = WikibaseStore(current_qid="Q1")
    store.add_entity("Q1", claims={"P84": [item("P84", "Q2")]})
    store.add_entity("Q2", labels={"nb": "Ubekreftet"})
    env = ScribuntoEnv(store=store)
    assert "ubekreftet" in box(env, arkitekt="Lokal").lower()
    out = box(env, arkitekt="Lokal", kun_kildebelagt="ja", referanser="nei")
    assert "Lokal" in out and "ubekreftet" not in out.lower() and "wd-alignment" not in out


def test_disabled_box_uses_local_title_without_label_lookups():
    store = WikibaseStore(current_qid="Q1")
    store.add_entity("Q1", labels={"nb": "Ekstern"})
    env = ScribuntoEnv(store=store, page_title="Lokal")
    out = box(env, wikidata="nei")
    assert "Lokal" in out and "Ekstern" not in out
    assert not store.entity_usage


def test_language_profile_for_image_and_caption():
    store = WikibaseStore(current_qid="Q1")
    store.add_entity("Q1", claims={"P18": [st("P18", "commonsMedia", "Photo.jpg", qualifiers={
        "P2096": [sn("P2096", "monolingualtext", caption, language=lang)
                  for lang, caption in [("nb", "Norsk"), ("en", "English")]]})]})
    out = box(ScribuntoEnv(store=store, content_language="en"))
    assert "[[File:Photo.jpg" in out and "English" in out and "Norsk" not in out


def test_unrenderable_work_cannot_outrank_a_real_source_or_satisfy_strict():
    work = make_ref({"P248": sn("P248", "wikibase-item", "Q987654")})
    store = WikibaseStore(current_qid="Q1")
    store.add_entity("Q1", claims={"P84": [item("P84", "Q2", references=[work])]})
    store.add_entity("Q2", labels={"nb": "Navn uten kilde"})
    env = ScribuntoEnv(store=store)
    assert "Navn uten kilde" not in box(env, kun_kildebelagt="ja")
    store.entities["Q1"]["claims"]["P84"][0]["references"].append(web())
    out = box(env, kun_kildebelagt="ja")
    assert "Navn uten kilde" in out
    assert any("example.org" in content for tag, content, _ in env.strip_markers.values() if tag == "ref")


@pytest.mark.parametrize("fmt", ["tall", "mengde", "url"])
def test_incompatible_format_never_renders_lua_table_address(fmt):
    store = WikibaseStore(current_qid="Q1")
    store.add_entity("Q1", claims={"P84": [item("P84", "Q2")]})
    env = ScribuntoEnv(store=store)
    out = env.invoke("Modul:WikidataOppskrift", "infoboks",
                     args={"grunnlag": "tom", "felt1": "P84", "format1": fmt})
    assert "table:" not in out and "0x" not in out and not any(t[0] == "ref" for t in env.strip_markers.values())
    assert env.warnings and "P84" in env.warnings[0]


def test_recipe_rejects_non_callable_domain_entry():
    env = ScribuntoEnv()
    out = env.invoke("Modul:WikidataOppskrift", "tabell",
                     args={"grunnlag": "stafett", "kolonne1": "tid", "format1": "MERKER", "visning": "dok"})
    assert "ukjent format" in out.lower()
