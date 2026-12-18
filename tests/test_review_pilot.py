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


def collection(store, rows):
    env = ScribuntoEnv(store=store, pages={"A": rows})
    return env.invoke("Modul:WikidataOppskrift", "tabell", args={"grunnlag": "bibliografi"},
                      parent_args={"data": "A"})


def index_row(group, keys):
    return "{{Wikidataindeks/rad|gruppe=" + group + "|liste=" + keys + "}}"


def test_index_paths_belong_to_their_target_group():
    store = WikibaseStore(current_qid="Q1")
    store.add_entity("Q2", labels={"nb": "Included"}, claims={"P50": [item("P50", "Q1")]})
    store.add_entity("Q3", labels={"nb": "Other"}, claims={"P50": [item("P50", "Q1")]})
    rows = index_row("Q1", "Q2 Q3@P629") + index_row("Q4", "Q2@P629 Q3@P50")
    out = collection(store, rows)
    assert "Included" in out and "Other" not in out


@pytest.mark.parametrize("broken", ["{{Wikidataindeks/rad|gruppe=Q1|liste=Q3",
                                    "{{Wikidataindeks/rad|gruppe=Q1|liste={{feil}}}}"])
def test_corrupt_row_must_not_produce_partial_index(broken):
    env = ScribuntoEnv(pages={"A": index_row("Q1", "Q2") + broken})
    reader = env.lua.globals().require("Modul:WikidataKjerne/dataside")
    result, message = reader.les("A")
    assert result is None and "rad" in message


def test_stale_candidates_rechecked_against_query_rank_and_all_edition_links():
    store = WikibaseStore(current_qid="Q1")
    store.add_entity("Q2", labels={"nb": "Old"}, claims={"P50": [
        item("P50", "Q1"), item("P50", "Q6", rank="preferred")]})
    store.add_entity("Q3", labels={"nb": "Edition"}, claims={
        "P50": [item("P50", "Q1")], "P629": [
            st("P629", "wikibase-item", snaktype="somevalue"), item("P629", "Q8")]})
    assert collection(store, index_row("Q1", "Q2 Q3")) == "Ingen treff."


def test_missing_qualifier_subject_does_not_create_an_empty_event():
    store = WikibaseStore()
    store.add_entity("Q1", labels={"nb": "Ada"}, claims={"P39": [
        st("P39", "wikibase-item", snaktype="novalue",
           qualifiers={"P580": sn("P580", "time", "+2000-01-01")})]})
    env = ScribuntoEnv(store=store, pages={"D:A": "{{Datoside/radmal|kid=Q5|liste=Q1@P39:P580}}"})
    out = env.invoke("Modul:Datoside", "side", parent_args={"data": "D:A", "dato": "2000-01-01"})
    assert "Ada" not in out and "Tiltredelser" not in out


def test_repeated_birth_is_one_event_with_both_sources():
    store = WikibaseStore()
    store.add_entity("Q1", labels={"nb": "Ada"}, claims={"P569": [
        st("P569", "time", "+2000-01-01", statement_id=str(i), references=[web(f"https://example.org/{i}")])
        for i in (1, 2)]})
    env = ScribuntoEnv(store=store, pages={"D:A": "{{Datoside/radmal|kid=Q5|liste=Q1@P569}}"})
    out = env.invoke("Modul:Datoside", "side", parent_args={"data": "D:A", "dato": "2000-01-01"})
    assert out.count("Ada") == 1
    assert sum(tag == "ref" for tag, *_ in env.strip_markers.values()) == 2


def medal_env():
    store = WikibaseStore(current_qid="Q1")
    store.add_entity("Q1", claims={"P527": [item("P527", "Q2")]})
    store.add_entity("Q9", labels={"nb": "Lag"}, claims={"P1344": [item("P1344", "Q1")]})
    store.add_entity("Q3", labels={"nb": "Ada"})
    store.add_entity("Q4", labels={"nb": "Brit"})
    award = sn("P166", "wikibase-item", "Q406039")
    team = item("P1923", "Q9", qualifiers={
        "P166": award, "P527": [sn("P527", "wikibase-item", "Q3"), sn("P527", "wikibase-item", "Q4")]},
        references=[web()])
    athlete = item("P710", "Q3", qualifiers={"P166": award, "P1268": sn("P1268", "wikibase-item", "Q9")},
                   references=[web("https://example.org/athlete")])
    store.add_entity("Q2", claims={"P1923": [team, team], "P710": [athlete]})
    return ScribuntoEnv(store=store)


@pytest.mark.parametrize("method", ["liste", "oversikt", "statistikk"])
def test_one_relay_medal_if_athlete_and_team_both_recorded(method):
    env = medal_env()
    out = env.invoke("Modul:Medaljer", method, args={"qid": "Q9" if method == "liste" else "Q1"})
    if method == "statistikk":
        assert "<td>1</td><td>0</td><td>0</td><td>1</td>" in out
    else:
        assert out.count("Ada") == 1 and out.count("Brit") == 1
    refs = [content for tag, content, _ in env.strip_markers.values() if tag == "ref"]
    assert len(refs) == 2 and any("athlete" in c for c in refs)


def test_conflicting_rank_qualifiers_do_not_award_gold():
    env = medal_env()
    claims = env.store.entities["Q2"]["claims"]
    claims["P1923"] = []
    claims["P710"][0]["qualifiers"]["P1352"] = [sn("P1352", "quantity", n) for n in [1, 4]]
    assert "Ingen medaljer" in env.invoke("Modul:Medaljer", "oversikt")
    assert env.warnings


def test_unverified_heat_class_cannot_mix_in_other_rounds():
    store = WikibaseStore(current_qid="Q1", resource_limit_qids={"Q2"})
    store.add_entity("Q1", claims={"P527": [item("P527", "Q2")]})
    store.add_entity("Q2", claims={"P710": [item("P710", "Q3")]})
    store.add_entity("Q3", labels={"nb": "Finalist"})
    env = ScribuntoEnv(store=store)
    out = env.invoke("Modul:Tabell/motor", "vis", args={1: "innledende_heat"})
    assert "Finalist" not in out and env.warnings


@pytest.mark.parametrize("base,column", [("verv", "verv"), ("befolkning", "folketall")])
def test_removing_default_sort_column_does_not_invalidate_recipe(base, column):
    env = ScribuntoEnv()
    out = env.invoke("Modul:WikidataOppskrift", "tabell",
                     args={"grunnlag": base, "kolonne1": column, "visning": "dok"})
    assert "wikitable" in out and not env.warnings


def test_recipe_date_sorting_and_missing_values_last():
    store = WikibaseStore(current_qid="Q1")
    store.add_entity("Q1", claims={"P39": [
        item("P39", "Q2"), item("P39", "Q3", qualifiers={"P580": sn("P580", "time", "+2020-01-01")}),
        item("P39", "Q4", qualifiers={"P580": sn("P580", "time", "+2010-01-01")})]})
    for i in range(2, 5):
        store.add_entity(f"Q{i}", labels={"nb": f"Rolle{i}"})
    env = ScribuntoEnv(store=store)
    out = env.invoke("Modul:WikidataOppskrift", "tabell", args={"grunnlag": "verv", "sorter": "fra"})
    assert out.index("Rolle4") < out.index("Rolle3") < out.index("Rolle2")


@pytest.mark.parametrize("unit,amount", [("Q723733", "75000"), ("Q7727", "1.25"), ("1", "75")])
def test_same_duration_format_in_heat_and_final(unit, amount):
    store = WikibaseStore(current_qid="Q1")
    store.add_entity("Q1", claims={"P527": [item("P527", "Q2")]})
    store.add_entity("Q2", claims={"P710": [item("P710", "Q3", qualifiers={
        "P2781": sn("P2781", "quantity", amount, unit=unit if unit == "1" else "http://www.wikidata.org/entity/" + unit)
    })]})
    env = ScribuntoEnv(store=store)
    heat = env.invoke("Modul:Tabell/motor", "vis", args={1: "heat"})
    final = env.invoke("Modul:Tabell/motor", "vis", args={1: "løp", "qid": "Q2"})
    assert "1:15,00" in heat and "1:15,00" in final


def test_a_property_id_is_not_a_valid_article_item():
    store = WikibaseStore(current_qid="Q1")
    store.add_entity("P50", labels={"nb": "Forfatteregenskap"})
    env = ScribuntoEnv(store=store)
    result = box(env, qid="P50")
    assert "Forfatteregenskap" not in result and env.warnings
    assert all(entity != "P50" for entity, _ in store.entity_usage)


def test_repeated_source_columns_do_not_repeat_notes():
    store = WikibaseStore(current_qid="Q1")
    store.add_entity("Q1", claims={"P710": [item("P710", "Q2", references=[web()])]})
    env = ScribuntoEnv(store=store)
    out = env.invoke("Modul:WikidataOppskrift", "tabell", args={
        "grunnlag": "individuell_tid", "kolonne1": "utøver", "kolonne2": "merknad", "kolonne3": "kilder"})
    assert out.count("UNIQ--ref") == 1
