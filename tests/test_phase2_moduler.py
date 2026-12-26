"""Tests for Phase 2 modules: Wikidatatekst (unified + Befolkning shim), Etterfølgerboks, and Wikidatalenker."""

from __future__ import annotations

from harness.fixtures import make_ref, make_snak, make_statement
from harness.scribunto import ScribuntoEnv, WikibaseStore


def _ref(url: str):
    return make_ref({"P854": make_snak("P854", "url", url)})


def test_wikidatatekst_and_befolkning_shim_parity():
    store = WikibaseStore()
    store.add_entity("Q585", labels={"nb": "Oslo"}, sitelinks={"nbwiki": "Oslo"}, claims={
        "P1082": [make_statement("P1082", "quantity", 717710,
                                 qualifiers={"P585": make_snak("P585", "time", "+2024-01-01")},
                                 references=[_ref("https://www.ssb.no/befolkning")])],
        "P36": [make_statement("P36", "wikibase-item", "Q10",
                               references=[_ref("https://snl.no/Oslo")])],
        "P6": [make_statement("P6", "wikibase-item", "Q20",
                              references=[_ref("https://www.oslo.kommune.no/")])],
    })
    store.add_entity("Q10", labels={"nb": "Oslo sentrum"}, sitelinks={"nbwiki": "Oslo sentrum"})
    store.add_entity("Q20", labels={"nb": "Anne Lindboe"}, sitelinks={"nbwiki": "Anne Lindboe"})

    env = ScribuntoEnv(store=store)
    bef_old = env.invoke("Modul:Befolkning", "vis", parent_args={"qid": "Q585"})
    bef_new = env.invoke("Modul:Wikidatatekst", "befolkning", parent_args={"qid": "Q585"})
    import re
    norm = lambda s: re.sub(r"UNIQ--ref-\d+-QINU", "UNIQ--ref-N-QINU", s)
    assert norm(bef_old) == norm(bef_new)
    assert "717" in bef_new and "2024" in bef_new

    kilde_old = env.invoke("Modul:Befolkning", "kilde", parent_args={"1": "P1082", "qid": "Q585"})
    kilde_new = env.invoke("Modul:Wikidatatekst", "kilde", parent_args={"1": "P1082", "qid": "Q585"})
    assert "UNIQ--ref-" in kilde_old and "UNIQ--ref-" in kilde_new

    adm = env.invoke("Modul:Wikidatatekst", "vis", parent_args={"felt": "adm_senter", "qid": "Q585"})
    assert "Oslo sentrum" in adm
    ordf = env.invoke("Modul:Wikidatatekst", "vis", parent_args={"felt": "ordfører", "qid": "Q585"})
    assert "Anne Lindboe" in ordf


def test_etterfolgerboks_merges_consecutive_terms_and_shows_sittende():
    store = WikibaseStore()
    store.add_entity("Q1", labels={"nb": "Statsminister"})
    store.add_entity("Q2", labels={"nb": "Forløper"})
    store.add_entity("Q3", labels={"nb": "Arvtaker"})
    store.add_entity("Q10", labels={"nb": "Politiker"}, claims={
        "P39": [
            make_statement("P39", "wikibase-item", "Q1", statement_id="s1", qualifiers={
                "P580": make_snak("P580", "time", "+2005-10-17"),
                "P582": make_snak("P582", "time", "+2009-10-19"),
                "P1365": make_snak("P1365", "wikibase-item", "Q2"),
            }, references=[_ref("https://www.regjeringen.no/1")]),
            make_statement("P39", "wikibase-item", "Q1", statement_id="s2", qualifiers={
                "P580": make_snak("P580", "time", "+2009-10-20"),
                "P582": make_snak("P582", "time", "+2013-10-16"),
                "P1366": make_snak("P1366", "wikibase-item", "Q3"),
            }, references=[_ref("https://www.regjeringen.no/2")]),
        ],
    })

    env = ScribuntoEnv(store=store)
    out = env.invoke("Modul:Etterfølgerboks", "vis", parent_args={"qid": "Q10", "merknader": "s1: Første regjering"})
    assert "wd-etterfolger" in out
    assert "Forløper" in out and "Arvtaker" in out
    # Two consecutive terms merged into one row spanning 2005–2013
    assert "2005–2013" in out
    assert "Første regjering" in out
    assert out.count("wd-etterfolger-embete") == 1

    # Living person with open-ended term -> Sittende
    store.add_entity("Q11", labels={"nb": "Nåværende"}, claims={
        "P39": [make_statement("P39", "wikibase-item", "Q1", qualifiers={
            "P580": make_snak("P580", "time", "+2021-10-14"),
            "P1365": make_snak("P1365", "wikibase-item", "Q3"),
        })],
    })
    out_live = env.invoke("Modul:Etterfølgerboks", "vis", parent_args={"qid": "Q11"})
    assert "''Sittende''" in out_live

    # No P39 statements -> empty string (no empty box)
    store.add_entity("Q12", labels={"nb": "Ingen verv"})
    assert env.invoke("Modul:Etterfølgerboks", "vis", parent_args={"qid": "Q12"}) == ""


def test_wikidatalenker_grouped_and_filtered():
    store = WikibaseStore()
    store.add_entity("Q41406", labels={"nb": "Edvard Munch"}, claims={
        "P856": [make_statement("P856", "url", "https://www.munchmuseet.no/")],
        "P4342": [make_statement("P4342", "external-id", "Edvard_Munch")],
        "P5080": [make_statement("P5080", "external-id", "Edvard_Munch")],
        "P345": [make_statement("P345", "external-id", "nm0612702")],
    })

    env = ScribuntoEnv(store=store)
    out = env.invoke("Modul:Wikidatalenker", "vis", parent_args={"qid": "Q41406", "overskrift": "ja"})
    assert "Offisielt nettsted" in out
    assert "https://snl.no/Edvard_Munch" in out
    assert "Store norske leksikon" in out
    assert "Norsk biografisk leksikon" in out
    assert ";Oppslagsverk" in out
    assert ";Film, musikk og kultur" in out
    assert "IMDb" in out

    # Filter to only oppslagsverk without official website
    filtered = env.invoke(
        "Modul:Wikidatalenker", "vis",
        parent_args={"qid": "Q41406", "grupper": "oppslagsverk", "nettsted": "nei", "utelat": "P5080"},
    )
    assert "Store norske leksikon" in filtered
    assert "Norsk biografisk leksikon" not in filtered
    assert "IMDb" not in filtered
    assert "Offisielt nettsted" not in filtered


def test_norsk_kommune_p37_og_p1549():
    store = WikibaseStore()
    store.add_entity("Q25167", labels={"nb": "bokmål"}, sitelinks={"nowiki": "Bokmål"})
    store.add_entity("Q25164", labels={"nb": "nynorsk"}, sitelinks={"nowiki": "Nynorsk"})
    store.add_entity("Q585", labels={"nb": "Oslo"}, sitelinks={"nowiki": "Oslo"}, claims={
        "P37": [
            make_statement("P37", "wikibase-item", "Q25167"),
            make_statement("P37", "wikibase-item", "Q25164", qualifiers={
                "P582": make_snak("P582", "time", "+1990-01-01"),
            }),
        ],
        "P1549": [
            make_statement("P1549", "monolingualtext", "osloborger", language="nb"),
            make_statement("P1549", "monolingualtext", "Oslovian", language="en"),
        ],
    })
    env = ScribuntoEnv(store=store)
    out = env.invoke("Modul:Infoboks/motor", "vis", args={"1": "norsk_kommune"}, parent_args={"qid": "Q585"})
    assert "osloborger" in out and "Oslovian" not in out
    assert "bokmål" in out and "nynorsk" not in out
