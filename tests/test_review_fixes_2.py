"""Regression tests for the second review round (17.12.2026).

1. Every Wikidata ID hard-coded in kildescore.json is pinned to what it really is on Wikidata.
2. |død=uten only hides the field; a Wikidata death date still means the person is dead.
3. List de-duplication by visible text only merges a linked and an unlinked entry.
4. Century precision follows Wikibase's ceil(year/100).
"""

from __future__ import annotations

import json
import re
from pathlib import Path

from harness.fixtures import make_ref, make_snak, make_statement
from harness.scribunto import ScribuntoEnv, WikibaseStore

KILDESCORE = Path(__file__).resolve().parent.parent / "wiki" / "Modul" / "WikidataKjerne" / "data" / "kildescore.json"

# English labels as they were on Wikidata 17.12.2026. If you add an ID to kildescore.json,
# look it up on wikidata.org and add it here: this is what catches a mistyped ID
# (earlier versions pointed at a Jeep model, an Indian village and a disambiguation page).
KJENTE_IDER = {
    # ekskluderEgenskaper
    "P143": "imported from Wikimedia project",
    "P887": "based on heuristic",
    "P1800": "Wikimedia database name",
    "P3452": "inferred from",
    "P4174": "Wikimedia username",
    "P4656": "Wikimedia import URL",
    "P7569": "Wikimedia page-version URL",
    "P7930": "Wikimedia community discussion URL",
    "P214": "VIAF cluster ID",
    # bibliotekKlasser
    "Q19595382": "Wikidata property for authority control for people",
    "Q18614948": "Wikidata property for authority control",
    "Q55650689": "Wikidata property for authority control for writers",
    "Q29547399": "Wikidata property to identify books",
    # ekskluderEnheter
    "Q54919": "Virtual International Authority File",
    "Q36524": "authority file",
    "Q2013": "Wikidata",
    "Q52": "Wikipedia",
    # enhetScore
    "Q2367019": "Statistics Norway",
    "Q1563206": "Norsk biografisk leksikon",
    "Q746368": "Great Norwegian Encyclopedia",
    "Q11992482": "Norsk kunstnerleksikon",
    "Q4582714": "Norwegian Biodiversity Information Centre",
    "Q142591415": "Norwegian Red List for Species 2021",
    "Q109016": "Stortinget",
    "Q25601729": "historical register of persons",
    "Q21540096": "World Bank Open Data",
    "Q3152127": "UNESCO Institute for Statistics",
    "Q5375741": "Encyclopædia Britannica Online",
    "Q36578": "Integrated Authority File",
    "Q19938912": "BnF authorities",
    "Q13219454": "Library of Congress Authorities",
    "Q4584301": "BIBSYS",
    # vanligeAutoriteter: properties and their works
    "P4342": "Great Norwegian Encyclopedia ID",
    "P5080": "Norsk biografisk leksikon ID",
    "P5081": "Norsk kunstnerleksikon ID",
    "P3072": "Storting person ID",
    "P4574": "Norwegian historical register of persons ID",
    "P227": "GND ID",
    "P244": "Library of Congress Authorities ID",
    "P268": "Bibliothèque nationale de France ID",
    "P213": "ISNI",
    "P245": "Union List of Artist Names ID",
    "P650": "RKDartists ID",
    "P1417": "Encyclopædia Britannica Online ID",
    "P356": "DOI",
    "Q423048": "International Standard Name Identifier",
    "Q2494649": "Union List of Artist Names",
    "Q758610": "RKD - Nederlands Instituut voor Kunstgeschiedenis",
}

# Work (P9073 «applicable 'stated in' value») that Wikidata itself gives for each fast-path property.
FORVENTET_VERK = {
    "P4342": "Q746368",
    "P5080": "Q1563206",
    "P5081": "Q11992482",
    "P4574": "Q25601729",
    "P227": "Q36578",
    "P244": "Q13219454",
    "P268": "Q19938912",
    "P213": "Q423048",
    "P245": "Q2494649",
    "P1417": "Q5375741",
}


def _alle_ider(konf: dict) -> set[str]:
    ider: set[str] = set()
    ider.update(konf.get("ekskluderEgenskaper", []))
    ider.update(konf.get("bibliotekKlasser", []))
    ider.update(konf.get("ekskluderEnheter", []))
    ider.update(konf.get("enhetScore", {}).keys())
    for pid, aut in konf.get("vanligeAutoriteter", {}).items():
        ider.add(pid)
        if aut.get("verkQid"):
            ider.add(aut["verkQid"])
    return ider


def test_alle_hardkodede_wikidata_ider_er_kjente():
    konf = json.loads(KILDESCORE.read_text(encoding="utf-8"))
    ukjente = sorted(_alle_ider(konf) - KJENTE_IDER.keys())
    assert ukjente == [], f"Unverified Wikidata IDs in kildescore.json: {ukjente} – look them up and add to KJENTE_IDER"


def test_hurtigtabell_bruker_samme_verk_som_wikidata():
    konf = json.loads(KILDESCORE.read_text(encoding="utf-8"))
    for pid, verk in FORVENTET_VERK.items():
        assert konf["vanligeAutoriteter"][pid]["verkQid"] == verk, pid
    assert "P4808" not in konf["vanligeAutoriteter"], "P4808 is the Royal Academy (London) ID, not histreg"


def test_nbl_referanse_navngir_riktig_verk():
    store = WikibaseStore(current_qid="Q41406")
    store.add_entity("Q1563979", labels={"nb": "Jeep Commander"})
    store.add_entity("Q1563206", labels={"nb": "Norsk biografisk leksikon"})
    store.add_entity(
        "Q41406",
        labels={"nb": "Edvard Munch"},
        claims={
            "P569": [
                make_statement(
                    "P569", "time", "+1863-12-12",
                    references=[make_ref({"P5080": make_snak("P5080", "external-id", "Edvard_Munch")})],
                )
            ],
            "P570": [make_statement("P570", "time", "+1944-01-23")],
        },
    )
    env = ScribuntoEnv(store=store, page_title="Edvard Munch")
    out = env.invoke("Modul:Infoboks/motor", "vis", args={"1": "biografi"}, parent_args={})
    refs = env.render_page(out + "\n== Referanser ==\n{{Referanser}}").references_html
    assert "Norsk biografisk leksikon" in refs
    assert "Jeep Commander" not in refs
    assert "https://nbl.snl.no/Edvard_Munch" in refs


def _dod_person_store() -> WikibaseStore:
    store = WikibaseStore(current_qid="Q7001")
    store.add_entity("Q5", labels={"nb": "menneske"})
    store.add_entity(
        "Q7001",
        labels={"nb": "Død Mann"},
        claims={
            "P31": [make_statement("P31", "wikibase-item", "Q5")],
            "P569": [make_statement("P569", "time", "+1950-03-01")],
            "P570": [make_statement("P570", "time", "+1990-05-05")],
        },
    )
    return store


def test_dod_uten_skjuler_bare_feltet():
    env = ScribuntoEnv(store=_dod_person_store(), page_title="Død Mann", current_date=(2026, 12, 17))
    out = env.invoke("Modul:Infoboks/motor", "vis", args={"1": "biografi"}, parent_args={"død": "uten"})
    assert "[[Kategori:Levende personer]]" not in out
    assert "(76 år)" not in out
    assert "5. mai 1990" not in out  # the field itself is still hidden
    assert "1. mars 1950" in out


def test_like_etiketter_pa_ulike_elementer_beholdes():
    store = WikibaseStore(current_qid="Q7100")
    store.add_entity("Q7110", labels={"nb": "Ola Hansen"})
    store.add_entity("Q7111", labels={"nb": "Ola Hansen"})
    store.add_entity("Q7112", labels={"nb": "Kari Hansen"})
    store.add_entity("Q7120", labels={"nb": "statsråd"}, sitelinks={"nowiki": "Statsråd (Norge)"})
    store.add_entity("Q7121", labels={"nb": "statsråd"}, sitelinks={"nowiki": "Statsråd (Danmark)"})
    store.add_entity(
        "Q7100",
        labels={"nb": "Far Hansen"},
        claims={
            "P40": [
                make_statement("P40", "wikibase-item", "Q7110", statement_id="a"),
                make_statement("P40", "wikibase-item", "Q7111", statement_id="b"),
                make_statement("P40", "wikibase-item", "Q7112", statement_id="c"),
            ],
            "P106": [
                make_statement("P106", "wikibase-item", "Q7120", statement_id="d"),
                make_statement("P106", "wikibase-item", "Q7121", statement_id="e"),
            ],
        },
    )
    env = ScribuntoEnv(store=store, page_title="Far Hansen")
    out = env.invoke("Modul:Infoboks/motor", "vis", args={"1": "biografi"}, parent_args={})
    barn = re.search(r'ib-rad--barn.*?</tr>', out, re.S).group(0)
    assert barn.count("Ola Hansen") == 2
    assert "Kari Hansen" in barn
    assert "[[Statsråd (Norge)|statsråd]]" in out
    assert "[[Statsråd (Danmark)|statsråd]]" in out


def test_aarhundre_folger_wikibase():
    env = ScribuntoEnv(store=WikibaseStore(), page_title="X")
    dato = env.lua.globals().require("Modul:WikidataKjerne/dato")

    def aarh(tid: str) -> str:
        return dato.formaterTid(env.to_lua({"time": tid, "precision": 7}))

    assert aarh("+1900-00-00T00:00:00Z") == "1800-tallet"
    assert aarh("+1850-00-00T00:00:00Z") == "1800-tallet"
    assert aarh("+1801-00-00T00:00:00Z") == "1800-tallet"
    assert aarh("+1800-00-00T00:00:00Z") == "1700-tallet"
    assert aarh("+2000-00-00T00:00:00Z") == "1900-tallet"
