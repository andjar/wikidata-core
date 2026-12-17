"""Tests for Modul:WikidataKjerne/utvalg, Modul:WikidataKjerne/navn, and Modul:Rødliste/Wikidata."""

from __future__ import annotations

from harness.fixtures import make_ref, make_snak, make_statement
from harness.scribunto import ScribuntoEnv, WikibaseStore, from_lua


def test_historical_place_names_oslo_and_trondheim():
    store = WikibaseStore(current_qid="Q1")
    store.add_entity(
        "Q585",
        labels={"nb": "Oslo"},
        sitelinks={"nowiki": "Oslo"},
        claims={
            "P1448": [
                make_statement(
                    "P1448",
                    "monolingualtext",
                    "Christiania",
                    language="nb",
                    qualifiers={
                        "P580": make_snak("P580", "time", "+1624-09-28", precision=11),
                        "P582": make_snak("P582", "time", "+1924-12-31", precision=11),
                    },
                    references=[make_ref({"P854": make_snak("P854", "url", "https://example.no/should-never-leak")})],
                ),
                make_statement(
                    "P1448",
                    "monolingualtext",
                    "Kristiania",
                    language="nb",
                    qualifiers={
                        "P580": make_snak("P580", "time", "+1877-01-01", precision=11),
                        "P582": make_snak("P582", "time", "+1924-12-31", precision=11),
                    },
                ),
            ]
        },
    )
    store.add_entity(
        "Q25804",
        labels={"nb": "Trondheim"},
        sitelinks={"nowiki": "Trondheim"},
        claims={
            "P1448": [
                make_statement(
                    "P1448",
                    "monolingualtext",
                    "Nidaros",
                    language="nn",
                    qualifiers={
                        "P580": make_snak("P580", "time", "+1930-01-01", precision=11),
                        "P582": make_snak("P582", "time", "+1931-03-06", precision=11),
                    },
                ),
            ]
        },
    )

    env = ScribuntoEnv(store=store)
    navn = env.lua.globals().require("Modul:WikidataKjerne/navn")
    kjerne = env.lua.globals().require("Modul:WikidataKjerne")

    # Oslo 1890: both Christiania (1624-1924) and Kristiania (1877-1924) match -> latest P580 wins
    n_1890, amb_1890 = navn.navnPaa("Q585", env.lua.table_from({"tall": 18900510, "aarsPresisjon": False, "aar": 1890}), kjerne)
    assert n_1890 == "Kristiania"
    assert amb_1890 is False

    # Trondheim 1930 (year precision only) lies completely inside 1930-01-01..1931-03-06
    n_1930, amb_1930 = navn.navnPaa("Q25804", env.lua.table_from({"tall": 19300000, "aarsPresisjon": True, "aar": 1930}), kjerne)
    assert n_1930 == "Nidaros"
    assert amb_1930 is False

    # Trondheim 1931 (year precision only) overlaps 1931-03-06 transition -> ambiguous, returns nil + True
    n_1931, amb_1931 = navn.navnPaa("Q25804", env.lua.table_from({"tall": 19310000, "aarsPresisjon": True, "aar": 1931}), kjerne)
    assert n_1931 is None
    assert amb_1931 is True

    # Zero strip markers / references leaked from Q585
    assert env.strip_markers == {}


def test_norwegian_red_list_mainland_svalbard_and_swedish_exclusion():
    store = WikibaseStore(current_qid="Q18498")  # Fjellrev
    store.add_entity("Q4582714", labels={"nb": "Artsdatabanken"})
    store.add_entity(
        "Q142591415",
        labels={"nb": "Norsk rødliste for arter 2021"},
        claims={
            "P629": [make_statement("P629", "wikibase-item", "Q3237455")],
            "P123": [make_statement("P123", "wikibase-item", "Q4582714")],
        },
    )
    store.add_entity("Q50365189", labels={"nb": "Norsk rødliste for arter 2015"}, claims={"P629": [make_statement("P629", "wikibase-item", "Q3237455")]})
    store.add_entity("Q999999", labels={"sv": "Artdatabanken 2025"}, claims={"P629": [make_statement("P629", "wikibase-item", "Q777777")]})

    ref_mainland = make_ref(
        {
            "P248": make_snak("P248", "wikibase-item", "Q142591415"),
            "P854": make_snak("P854", "url", "https://lister.artsdatabanken.no/rodlisteforarter/2021/369"),
        }
    )
    ref_svalbard = make_ref(
        {
            "P248": make_snak("P248", "wikibase-item", "Q142591415"),
            "P854": make_snak("P854", "url", "https://lister.artsdatabanken.no/rodlisteforarter/2021/370"),
        }
    )

    store.add_entity(
        "Q18498",
        labels={"nb": "fjellrev"},
        claims={
            "P14254": [
                # Swedish statement: must be excluded
                make_statement(
                    "P14254",
                    "wikibase-item",
                    "Q278113",
                    qualifiers={"P3680": make_snak("P3680", "wikibase-item", "Q999999")},
                    references=[ref_mainland],
                ),
                # Older Norwegian 2015 mainland (EN)
                make_statement(
                    "P14254",
                    "wikibase-item",
                    "Q96377276",
                    qualifiers={
                        "P1001": make_snak("P1001", "wikibase-item", "Q98059339"),
                        "P3680": make_snak("P3680", "wikibase-item", "Q50365189"),
                        "P585": make_snak("P585", "time", "+2015-11-18", precision=11),
                    },
                    references=[ref_mainland],
                ),
                # Newer Norwegian 2021 mainland (CR)
                make_statement(
                    "P14254",
                    "wikibase-item",
                    "Q219127",
                    qualifiers={
                        "P1001": make_snak("P1001", "wikibase-item", "Q98059339"),
                        "P3680": make_snak("P3680", "wikibase-item", "Q142591415"),
                        "P585": make_snak("P585", "time", "+2021-11-24", precision=11),
                    },
                    references=[ref_mainland],
                ),
                # Svalbard 2021 (LC)
                make_statement(
                    "P14254",
                    "wikibase-item",
                    "Q211005",
                    qualifiers={
                        "P1001": make_snak("P1001", "wikibase-item", "Q25231"),
                        "P3680": make_snak("P3680", "wikibase-item", "Q142591415"),
                        "P585": make_snak("P585", "time", "+2021-11-24", precision=11),
                    },
                    references=[ref_svalbard],
                ),
            ]
        },
    )

    env = ScribuntoEnv(store=store, page_title="Fjellrev")
    out = env.invoke("Modul:Rødliste/Wikidata", "norsk", args={"qid": "Q18498"}, parent_args={})
    cite = env.render_page(out + "\n== Referanser ==\n{{Referanser}}")

    assert "Status_iucn3.1_reg-CR-no.svg" in cite.html
    assert "CR &mdash;" in cite.html
    assert "Kritisk truet" in cite.html
    assert "(2021)" in cite.html
    assert "For fastlandet:" in cite.html
    assert "Status_iucn3.1_reg-LC-no.svg" in cite.html
    assert "LC &mdash;" in cite.html
    assert "Livskraftig" in cite.html
    assert "For Svalbard:" in cite.html
    # Mainland appears before Svalbard
    assert cite.html.index("Kritisk truet") < cite.html.index("For Svalbard:")
    # 2015 edition was superseded by 2021
    assert "Sterkt truet" not in cite.html
    assert "Modul:Infoboks/styles.css" in cite.templatestyles
    # Full CS1 references rendered in == Referanser ==
    assert len(cite.entries) == 2
    assert "Norsk rødliste for arter 2021" in cite.references_html
    assert "Artsdatabanken" in cite.references_html

    # Mainland-only assessment omits "For fastlandet:" heading
    store_gaupe = WikibaseStore(current_qid="Q43360")
    store_gaupe.add_entity("Q142591415", labels={"nb": "Norsk rødliste for arter 2021"}, claims={"P629": [make_statement("P629", "wikibase-item", "Q3237455")]})
    store_gaupe.add_entity(
        "Q43360",
        labels={"nb": "gaupe"},
        claims={
            "P14254": [
                make_statement(
                    "P14254",
                    "wikibase-item",
                    "Q96377276",
                    qualifiers={
                        "P1001": make_snak("P1001", "wikibase-item", "Q98059339"),
                        "P3680": make_snak("P3680", "wikibase-item", "Q142591415"),
                        "P585": make_snak("P585", "time", "+2021-11-24", precision=11),
                    },
                    references=[ref_mainland],
                )
            ]
        },
    )
    env_gaupe = ScribuntoEnv(store=store_gaupe, page_title="Gaupe")
    out_gaupe = env_gaupe.invoke("Modul:Rødliste/Wikidata", "norsk", args={"qid": "Q43360"}, parent_args={})
    assert "Status_iucn3.1_reg-EN-no.svg" in out_gaupe
    assert "For fastlandet:" not in out_gaupe

    # EX uses version 3.1 template fallback (since Mal:Rødliste/3.1regEX does not exist on nowiki)
    store_ex = WikibaseStore(current_qid="Q555")
    store_ex.add_entity("Q142591415", labels={"nb": "Norsk rødliste for arter 2021"}, claims={"P629": [make_statement("P629", "wikibase-item", "Q3237455")]})
    store_ex.add_entity(
        "Q555",
        labels={"nb": "geirfugl"},
        claims={
            "P14254": [
                make_statement(
                    "P14254",
                    "wikibase-item",
                    "Q237350",
                    qualifiers={
                        "P1001": make_snak("P1001", "wikibase-item", "Q98059339"),
                        "P3680": make_snak("P3680", "wikibase-item", "Q142591415"),
                    },
                    references=[ref_mainland],
                )
            ]
        },
    )
    env_ex = ScribuntoEnv(store=store_ex, page_title="Geirfugl")
    out_ex = env_ex.invoke("Modul:Rødliste/Wikidata", "norsk", args={"qid": "Q555"}, parent_args={})
    assert ("Rødliste", {"1": "EX", "2": "3.1"}) in env_ex.expand_template_calls
    assert "Status_iucn3.1_EX-no.svg" in out_ex

    # Local value + Wikidata triggers tracking category
    env2 = ScribuntoEnv(store=store, page_title="Fjellrev")
    out_lokal = env2.invoke("Modul:Rødliste/Wikidata", "norsk", args={"qid": "Q18498"}, parent_args={"rødlistestatusno": "CR (lokal)"})
    assert "Sider med norsk rødlistestatus både lokalt og på Wikidata" in out_lokal
    assert "CR (lokal)" in out_lokal

    # uten hides row
    out_uten = env2.invoke("Modul:Rødliste/Wikidata", "norsk", args={"qid": "Q18498"}, parent_args={"rødlistestatusno": "uten"})
    assert out_uten == ""


def test_quantity_conflicts_include_the_unit():
    env = ScribuntoEnv()
    select = env.lua.globals().require("Modul:WikidataKjerne/utvalg").utvalg
    statements = env.to_lua([
        make_statement("P2048", "quantity", 2, unit="http://www.wikidata.org/entity/" + unit)
        for unit in ("Q11573", "Q11573", "Q174728")
    ])
    spec = env.to_lua({"konflikt": "vis_alle", "sporing": {}})
    assert len(select(None, spec, statements)[1].utsagn) == 2
    assert spec.sporing.motstridendeWikidata
    assert len(select(None, env.to_lua({"konflikt": "skjul"}), statements)) == 0


def test_group_order_and_numeric_limit():
    env = ScribuntoEnv()
    select = env.lua.globals().require("Modul:WikidataKjerne/utvalg").utvalg
    statements = env.to_lua([
        make_statement("P1082", "quantity", 10, qualifiers={"P518": make_snak("P518", "wikibase-item", qid)})
        for qid in ("Q1", "Q2")
    ])
    spec = env.to_lua({"grupper": "P518", "gruppeRekkefolge": ["Q2", "Q2"]})
    groups = select(None, spec, statements)
    assert [groups[i].gruppe for i in range(1, len(groups) + 1)] == ["Q2", "Q1"]
    assert len(select(None, env.to_lua({"velg": 0}), statements)) == 0
