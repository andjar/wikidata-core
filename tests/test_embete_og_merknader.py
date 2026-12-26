"""Tests for universal |merknader= and generalized Tabell/embete."""

from __future__ import annotations

from harness.fixtures import make_snak, make_statement
from harness.scribunto import ScribuntoEnv, WikibaseStore


def _office_store():
    store = WikibaseStore()
    store.add_entity("Q100", labels={"nb": "Eksempelembete"}, claims={
        "P31": [make_statement("P31", "wikibase-item", "Q294414")],
    })
    store.add_entity("Q200", labels={"nb": "Eksempelorganisasjon"}, claims={
        "P2388": [make_statement("P2388", "wikibase-item", "Q100")],
    })
    store.add_entity("Q1", labels={"nb": "Per Hansen"}, claims={
        "P39": [make_statement("P39", "wikibase-item", "Q100", statement_id="Q1$st1", qualifiers={
            "P580": make_snak("P580", "time", "+1990-01-01"),
            "P582": make_snak("P582", "time", "+1995-12-31"),
        })],
    })
    store.add_entity("Q2", labels={"nb": "Kari Nordmann"}, claims={
        "P39": [make_statement("P39", "wikibase-item", "Q100", statement_id="Q2$st2", qualifiers={
            "P580": make_snak("P580", "time", "+1996-01-01"),
            "P582": make_snak("P582", "time", "+2000-12-31"),
        })],
    })
    store.add_entity("Q3", labels={"nb": "Ola Bakke"}, claims={
        "P39": [make_statement("P39", "wikibase-item", "Q100", statement_id="Q3$st3", qualifiers={
            "P580": make_snak("P580", "time", "+2001-01-01"),
        })],
    })
    return store


def test_embete_direct_elements_and_autohiding_merknad_column():
    store = _office_store()
    env = ScribuntoEnv(store=store, page_title="Test")
    # Without merknader, the Merknad column should stay hidden
    out_plain = env.invoke(
        "Modul:Tabell/motor", "vis",
        args={"1": "embete"},
        parent_args={"qid": "Q100", "elementer": "Q1,Q2,Q3"},
    )
    assert "Per Hansen" in out_plain and "Kari Nordmann" in out_plain and "Ola Bakke" in out_plain
    assert ">Merknad<" not in out_plain
    assert "wd-tabell" in out_plain
    assert "wd-rad-sittende" in out_plain

    # With merknader (statement ID, QID (YYYY), QID, and timeline note), Merknad column appears
    notes = "\n".join([
        "Q1$st1: Første periode",
        "Q2 (1996): Fungerende",
        "Q3: Gjenvalgt",
        "1985–1989: Midlertidig styre",
        "Q999: Ubrukt merknad",
    ])
    out_notes = env.invoke(
        "Modul:Tabell/motor", "vis",
        args={"1": "embete"},
        parent_args={"qid": "Q100", "elementer": "Q1,Q2,Q3", "merknader": notes},
    )
    assert ">Merknad<" in out_notes
    assert "Første periode" in out_notes
    assert "Fungerende" in out_notes
    assert "Gjenvalgt" in out_notes
    assert "Midlertidig styre" in out_notes
    assert "wd-merknad-celle" in out_notes
    assert "wd-rad-merknad" in out_notes
    assert any("Q999" in w for w in env.warnings)


def test_embete_verv_egenskap_resolution_and_neutral_notice():
    store = _office_store()
    env = ScribuntoEnv(store=store, page_title="Test")
    out = env.invoke(
        "Modul:Tabell/motor", "vis",
        args={"1": "embete"},
        parent_args={"qid": "Q200", "elementer": "Q1,Q2", "vervEgenskap": "P2388"},
    )
    assert "Per Hansen" in out and "Kari Nordmann" in out

    missing = env.invoke(
        "Modul:Tabell/motor", "vis",
        args={"1": "embete"},
        parent_args={"qid": "Q200"},
    )
    assert 'class="error"' in missing and "ingen data" in missing


def test_sport_nasjon_nullstill_cache_and_poeng_vind():
    env = ScribuntoEnv()
    sport = env.lua.globals().require("Modul:Tabell/format/sport")
    assert sport.poeng is not None and sport.vind is not None
    assert sport.nullstillCache is not None
    sport.nullstillCache()
