"""Tests for Modul:WikidataKjerne and Modul:WikidataKjerne/dato (guardrails, caching, UTC dates, telemetry)."""

from __future__ import annotations

from harness.fixtures import make_ref, make_snak, make_statement
from harness.scribunto import ScribuntoEnv, WikibaseStore, from_lua


def test_aspect_minimization_and_per_parse_memoization():
    store = WikibaseStore(current_qid="Q41406")
    store.add_entity(
        "Q41406",
        labels={"nb": "Edvard Munch"},
        sitelinks={"nowiki": "Edvard Munch"},
        claims={
            "P106": [make_statement("P106", "wikibase-item", "Q1028181")],
        },
    )
    store.add_entity("Q1028181", labels={"nb": "kunstmaler"}, sitelinks={"nowiki": "Maler"})

    env = ScribuntoEnv(store=store)
    kjerne = env.lua.globals().require("Modul:WikidataKjerne")

    # Query same (QID, PID) and label 5 times
    for _ in range(5):
        stmts = kjerne.hentBesteUtsagn("Q41406", "P106")
        assert len(from_lua(stmts)) == 1
        assert kjerne.hentEtikett("Q1028181") == "kunstmaler"
        assert kjerne.hentSitelink("Q1028181") == "Maler"

    # Exactly 3 bridge calls (1 getBestStatements, 1 getLabelWithLang, 1 getSitelink)
    assert store.wikibase_calls == 3
    aspects = {aspect for _, aspect in store.entity_usage}
    assert "X" not in aspects
    assert "O" not in aspects
    assert ("Q41406", "C.P106") in store.entity_usage
    assert ("Q1028181", "L.nb") in store.entity_usage
    assert ("Q1028181", "S") in store.entity_usage


def test_snaktype_guardrails_and_language_fallback_span():
    store = WikibaseStore(current_qid="Q1")
    store.add_entity("Q2", labels={"en": "Foreign Institution"})
    env = ScribuntoEnv(store=store)
    kjerne = env.lua.globals().require("Modul:WikidataKjerne")

    sv_some = from_lua(kjerne.lesSnakVerdi(env.to_lua(make_statement("P19", "wikibase-item", snaktype="somevalue")["mainsnak"])))
    assert sv_some["snaktype"] == "somevalue"
    assert sv_some["verdi"] == "ukjent"

    sv_none = from_lua(kjerne.lesSnakVerdi(env.to_lua(make_statement("P19", "wikibase-item", snaktype="novalue")["mainsnak"])))
    assert sv_none["snaktype"] == "novalue"
    assert sv_none.get("verdi") is None

    lbl = kjerne.hentEtikett("Q2")
    assert lbl == '<span lang="en">Foreign Institution</span>'


def test_get_referenced_entity_id_three_way_contract():
    store = WikibaseStore(current_qid="Q99")
    store.add_entity("Q50", claims={"P31": [make_statement("P31", "wikibase-item", "Q5")]})
    store.add_entity("Q99", claims={"P31": [make_statement("P31", "wikibase-item", "Q515")]})
    store.resource_limit_qids.add("Q999")

    env = ScribuntoEnv(store=store)
    kjerne = env.lua.globals().require("Modul:WikidataKjerne")
    targets = env.lua.table_from(["Q5"])

    treff, uavklart = kjerne.sjekkInstansAv("Q50", targets)
    assert treff == "Q5"
    assert uavklart is False

    treff2, uavklart2 = kjerne.sjekkInstansAv("Q99", targets)
    assert treff2 is False
    assert uavklart2 is False

    # Resource limit abort -> fail-open (uavklart=True, no error)
    treff3, uavklart3 = kjerne.sjekkInstansAv("Q999", targets)
    assert treff3 is False
    assert uavklart3 is True


def test_mw_date_ages_and_norwegian_formatting():
    env = ScribuntoEnv(current_date=(2026, 3, 15))
    dato = env.lua.globals().require("Modul:WikidataKjerne/dato")

    # Born 1960-03-16 -> still 65 on 2026-03-15
    alder_foer = dato.beregnAlder(env.lua.table_from({"time": "+1960-03-16T00:00:00Z", "precision": 11}), None)
    assert alder_foer == 65

    # Born 1960-03-15 -> turns 66 today
    alder_paa = dato.beregnAlder(env.lua.table_from({"time": "+1960-03-15T00:00:00Z", "precision": 11}), None)
    assert alder_paa == 66

    # Death age: Henrik Ibsen 1828-03-20 .. 1906-05-23 -> 78
    alder_doed = dato.beregnAlder(
        env.lua.table_from({"time": "+1828-03-20T00:00:00Z", "precision": 11}),
        env.lua.table_from({"time": "+1906-05-23T00:00:00Z", "precision": 11}),
    )
    assert alder_doed == 78

    # Precision formats
    assert dato.formaterTid(env.lua.table_from({"time": "+1863-12-12T00:00:00Z", "precision": 11})) == "12. desember 1863"
    assert dato.formaterTid(env.lua.table_from({"time": "+1863-12-00T00:00:00Z", "precision": 10})) == "desember 1863"
    assert dato.formaterTid(env.lua.table_from({"time": "+1863-00-00T00:00:00Z", "precision": 9})) == "1863"
    assert dato.formaterTid(env.lua.table_from({"time": "-0044-03-15T00:00:00Z", "precision": 11})) == "15. mars 44 f.Kr."

    # Norwegian number grouping (minimumGroupingDigits = 2) and strict number type check
    import pytest

    lang = env.lua.globals().mw.language.getContentLanguage()
    assert lang.formatNum(lang, 5000) == "5000"
    assert lang.formatNum(lang, 709037) == "709\u00a0037"
    with pytest.raises(Exception, match="bad argument #1 to 'formatNum'"):
        lang.formatNum(lang, "709037")


def test_date_linking_policy_modes_and_citation_isolation():
    store = WikibaseStore(current_qid="Q500")
    store.add_entity(
        "Q500",
        labels={"nb": "Testobjekt"},
        claims={
            "P571": [
                make_statement(
                    "P571",
                    "time",
                    "+2011-07-22",
                    precision=11,
                    references=[
                        make_ref(
                            {
                                "P854": make_snak("P854", "url", "https://example.no/kilde"),
                                "P1476": make_snak("P1476", "monolingualtext", "Kildeartikkel", language="nb"),
                                "P813": make_snak("P813", "time", "+2025-12-13", precision=11),
                            }
                        )
                    ],
                )
            ],
            "P569": [make_statement("P569", "time", "+1863-12-12", precision=11)],
        },
    )
    env = ScribuntoEnv(store=store, page_title="Test", existing_pages={"22. juli 2011"})
    dato = env.lua.globals().require("Modul:WikidataKjerne/dato")

    july22 = env.to_lua({"time": "+2011-07-22T00:00:00Z", "precision": 11})
    dec12 = env.to_lua({"time": "+1863-12-12T00:00:00Z", "precision": 11})

    # Plain by default and when lenke is omitted (used by citations)
    assert dato.formaterTid(july22) == "22. juli 2011"
    assert dato.formaterTid(july22, env.to_lua({"lenke": "ingen"})) == "22. juli 2011"
    assert dato.formaterTid(july22, env.to_lua({"lenke": "spesifikk"})) == "[[22. juli 2011]]"
    assert dato.formaterTid(july22, env.to_lua({"lenke": "spesifikk_hvis_finnes"})) == "[[22. juli 2011]]"
    assert dato.formaterTid(dec12, env.to_lua({"lenke": "spesifikk_hvis_finnes"})) == "12. desember 1863"
    assert dato.formaterTid(july22, env.to_lua({"lenke": "dag_og_aar"})) == "[[22. juli]] [[2011]]"

    # End-to-end infobox with date linking enabled keeps citation dates unlinked in == Referanser ==
    motor = env.lua.globals().require("Modul:Infoboks/motor")
    frame = env._make_frame(args={"1": "norsk_kommune"}, parent_args={})
    out = str(motor.tegn(frame, "norsk_kommune", env.to_lua({"datoLenke": "spesifikk_hvis_finnes"})))
    cite = env.render_page(out + "\n== Referanser ==\n{{Referanser}}")
    assert "[[22. juli 2011]]" in cite.html
    assert "Besøkt 13. desember 2025." in cite.references_html
    assert "[[13. desember 2025]]" not in cite.references_html


def test_local_dates_ignore_reference_metadata_and_unrelated_numbers():
    dato = ScribuntoEnv().lua.globals().require("Modul:WikidataKjerne/dato")
    assert dato.parsLokalDato("ukjent<ref name='a'/> <ref>Besøkt 2024</ref>") is None
    assert dato.parsLokalDato("ukjent <!-- 2020 --> {{kilde|år=2021}}") is None
    assert dato.parsLokalDato("ID 123456") is None
    assert dato.parsLokalDato("[[750]]<REF>Utgitt 2024</REF>").aarNum == 750


def test_short_bce_year_is_distinct_from_day_of_month():
    store = WikibaseStore(current_qid="Q1")
    store.add_entity("Q1", claims={"P31": [make_statement("P31", "wikibase-item", "Q5")]})
    env = ScribuntoEnv(store=store)
    dato = env.lua.globals().require("Modul:WikidataKjerne/dato")
    assert dato.lokalTilTidVerdi("15. mars 44 f.Kr.").time == "-0044-03-15T00:00:00Z"
    assert dato.lokalTilTidVerdi("15. mars") is None
    core = env.lua.globals().require("Modul:WikidataKjerne")
    assert not core.erLevendePerson("Q1", env.to_lua({"født": "44 f. Kr."}))
