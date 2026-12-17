"""Regression tests covering all 16 major, moderate, and minor code review findings."""

from __future__ import annotations

import json
import pytest

from harness.fixtures import make_ref, make_snak, make_statement
from harness.scribunto import ScribuntoEnv, WikibaseStore, from_lua
from tools.generate_templatedata import PROSE_TEMPLATEDATA, TEMPLATEDATA_RE
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def test_major1_dead_historical_people_with_somevalue_or_over_115_years():
    store = WikibaseStore(current_qid="Q1001")
    # 1650-03-01 with P570 = somevalue ("unknown death date")
    store.add_entity(
        "Q1001",
        labels={"nb": "Historisk Person 1650"},
        claims={
            "P31": [make_statement("P31", "wikibase-item", "Q5")],
            "P569": [make_statement("P569", "time", "+1650-03-01", precision=11)],
            "P570": [make_statement("P570", "time", snaktype="somevalue")],
        },
    )
    # 1702 (year-only) with NO P570 at all -> > 115 years ago, never living!
    store.add_entity(
        "Q1002",
        labels={"nb": "Historisk Person 1702"},
        claims={
            "P31": [make_statement("P31", "wikibase-item", "Q5")],
            "P569": [make_statement("P569", "time", "+1702-00-00", precision=9)],
        },
    )

    env1 = ScribuntoEnv(store=store, page_title="Historisk Person 1650", current_date=(2026, 12, 16))
    kjerne1 = env1.lua.globals().require("Modul:WikidataKjerne")
    assert kjerne1.erLevendePerson("Q1001") is False
    out1 = env1.invoke("Modul:Infoboks/motor", "vis", args={"1": "biografi"}, parent_args={})
    assert "376 år" not in out1
    assert "Levende personer" not in out1
    assert "ukjent" in out1

    store.current_qid = "Q1002"
    env2 = ScribuntoEnv(store=store, page_title="Historisk Person 1702", current_date=(2026, 12, 16))
    kjerne2 = env2.lua.globals().require("Modul:WikidataKjerne")
    assert kjerne2.erLevendePerson("Q1002") is False
    out2 = env2.invoke("Modul:Infoboks/motor", "vis", args={"1": "biografi"}, parent_args={})
    assert "324 år" not in out2
    assert "Levende personer" not in out2


def test_major2_blp_sourcing_decoupled_from_referanser_nei_and_covers_all_fields():
    store = WikibaseStore(current_qid="Q2001")
    nbl_ref = make_ref({"P5080": make_snak("P5080", "external-id", "Levende_NBL")})
    store.add_entity("Q585", labels={"nb": "Oslo"}, sitelinks={"nowiki": "Oslo"})
    store.add_entity("Q218998", labels={"nb": "Statsminister"}, sitelinks={"nowiki": "Statsminister"})
    store.add_entity(
        "Q2001",
        labels={"nb": "Levende Eksempel"},
        claims={
            "P31": [make_statement("P31", "wikibase-item", "Q5")],
            # Unsourced birth date & birthplace & office; sourced death/cause doesn't apply (living)
            "P569": [make_statement("P569", "time", "+1980-05-01")],
            "P19": [make_statement("P19", "wikibase-item", "Q585")],
            "P39": [make_statement("P39", "wikibase-item", "Q218998")],
        },
    )

    # Even with referanser=nei, kun_kildebelagt=ja MUST still hide unsourced birth date, birthplace, and P39 office!
    env = ScribuntoEnv(store=store, page_title="Levende Eksempel", current_date=(2026, 12, 16))
    out = env.invoke(
        "Modul:Infoboks/motor",
        "vis",
        args={"1": "person_med_verv"},
        parent_args={"kun_kildebelagt": "ja", "referanser": "nei"},
    )
    assert "1. mai 1980" not in out
    assert "[[Oslo]]" not in out
    assert "Statsminister" not in out

    # Without kun_kildebelagt=ja, referanser=nei must still flag blpUtenKilde tracking
    env2 = ScribuntoEnv(store=store, page_title="Levende Eksempel", current_date=(2026, 12, 16))
    out2 = env2.invoke("Modul:Infoboks/motor", "vis", args={"1": "person_med_verv"}, parent_args={"referanser": "nei"})
    assert "Levende personer med ukildebelagte Wikidata-opplysninger i infoboks" in out2

    # Unsourced P509 (dødsårsak) must also be hidden when kun_kildebelagt=ja
    store.add_entity("Q221114", labels={"nb": "lungebetennelse"}, sitelinks={"nowiki": "Lungebetennelse"})
    store.add_entity(
        "Q2002",
        labels={"nb": "Død Person"},
        claims={
            "P31": [make_statement("P31", "wikibase-item", "Q5")],
            "P570": [make_statement("P570", "time", "+2010-01-01", references=[nbl_ref])],
            "P509": [make_statement("P509", "wikibase-item", "Q221114")],
        },
    )
    store.current_qid = "Q2002"
    env3 = ScribuntoEnv(store=store, page_title="Død Person")
    out3 = env3.invoke("Modul:Infoboks/motor", "vis", args={"1": "biografi"}, parent_args={"kun_kildebelagt": "ja"})
    assert "lungebetennelse" not in out3
    assert "1. januar 2010" in out3


def test_major3_entity_access_limit_and_lazy_oslo_population_scoring():
    store = WikibaseStore(current_qid="Q585", entity_access_limit=500)
    store.add_entity("Q2367019", labels={"nb": "Statistisk sentralbyrå"})
    ssb_ref = make_ref({"P248": make_snak("P248", "wikibase-item", "Q2367019")})

    pop_claims = []
    # 60 older historical population claims pointing to 60 distinct P248 work items
    for yr in range(1950, 2010):
        wq = f"Q{800000 + yr}"
        store.add_entity(wq, labels={"nb": f"Folketelling {yr}"})
        pop_claims.append(
            make_statement(
                "P1082",
                "quantity",
                400000 + yr,
                qualifiers={"P585": make_snak("P585", "time", f"+{yr}-01-01", precision=11)},
                references=[make_ref({"P248": make_snak("P248", "wikibase-item", wq)})],
            )
        )
    # 1 newest 2025 claim from SSB
    pop_claims.append(
        make_statement(
            "P1082",
            "quantity",
            724290,
            qualifiers={"P585": make_snak("P585", "time", "+2025-01-01", precision=11)},
            references=[ssb_ref],
        )
    )
    store.add_entity("Q585", labels={"nb": "Oslo"}, claims={"P1082": pop_claims})

    env = ScribuntoEnv(store=store, page_title="Oslo")
    kjerne = env.lua.globals().require("Modul:WikidataKjerne")
    bef = kjerne.hentBefolkning(env.to_lua({"qid": "Q585", "krevKilde": True, "frame": env._make_frame()}))
    assert bef.belop == "724290"
    # Only Q585 + newest winning SSB Q2367019 accessed (2 entities, NOT 62!)
    assert len(store.accessed_entities) <= 3

    # Harness actually enforces 500-entity limit
    store_limit = WikibaseStore(entity_access_limit=2)
    store_limit.get_all_statements("Q1", "P31")
    store_limit.get_all_statements("Q2", "P31")
    with pytest.raises(RuntimeError, match="entity access limit exceeded"):
        store_limit.get_all_statements("Q3", "P31")


def test_major4_no_mw_date_and_safe_invalid_blokker_and_invalid_qid():
    store = WikibaseStore(current_qid="Q41406")
    store.add_entity("Q41406", labels={"nb": "Edvard Munch"})

    env = ScribuntoEnv(store=store, page_title="Edvard Munch")
    assert env.lua.globals()["mw"]["date"] is None

    # Unknown blokker= emits warning instead of crashing
    out_blk = env.invoke(
        "Modul:Infoboks/motor",
        "vis",
        args={"1": "biografi"},
        parent_args={"blokker": "idrettsutøver"},
    )
    assert "<table" in out_blk
    assert any("idrettsutøver" in w for w in env.warnings)

    # Invalid qid= emits warning instead of throwing Scribunto error
    env2 = ScribuntoEnv(store=store, page_title="Edvard Munch")
    out_qid = env2.invoke(
        "Modul:Infoboks/motor",
        "vis",
        args={"1": "biografi"},
        parent_args={"qid": "ikke_en_qid"},
    )
    assert "<table" in out_qid
    assert any("ikke_en_qid" in w for w in env2.warnings)


def test_moderate1_to_7_and_minor1_to_5():
    # Moderate 1: velg='alle' gets normal statements alongside preferred
    store = WikibaseStore(current_qid="Q3001")
    store.add_entity("Q11", labels={"nb": "Statsminister"}, sitelinks={"nowiki": "Statsminister"})
    store.add_entity("Q12", labels={"nb": "Finansminister"}, sitelinks={"nowiki": "Finansminister"})
    store.add_entity(
        "Q3001",
        labels={"nb": "Politiker"},
        claims={
            "P39": [
                make_statement("P39", "wikibase-item", "Q11", rank="preferred", qualifiers={"P580": make_snak("P580", "time", "+2005-01-01")}),
                make_statement("P39", "wikibase-item", "Q12", rank="normal", qualifiers={"P580": make_snak("P580", "time", "+1997-01-01")}),
            ]
        },
    )
    env = ScribuntoEnv(store=store, page_title="Politiker")
    out_v = env.invoke("Modul:Infoboks/motor", "vis", args={"1": "biografi"}, parent_args={})
    assert "Statsminister" in out_v
    assert "Finansminister" in out_v
    assert out_v.index("Statsminister") < out_v.index("Finansminister")

    # Moderate 2 & Minor 2: velg={eldste=...} picks dated before undated, and sorts BCE < CE
    utvalg = env.lua.globals().require("Modul:WikidataKjerne/utvalg")
    eld_stmts = env.to_lua(
        [
            make_statement("P800", "wikibase-item", "Q11"),  # undated
            make_statement("P800", "wikibase-item", "Q12", qualifiers={"P585": make_snak("P585", "time", "+1850-01-01")}),
            make_statement("P800", "wikibase-item", "Q13", qualifiers={"P585": make_snak("P585", "time", "-0044-03-15")}),
            make_statement("P800", "wikibase-item", "Q14", qualifiers={"P585": make_snak("P585", "time", "-0500-01-01")}),
        ]
    )
    gr_eld = utvalg.utvalg("Q3001", env.to_lua({"property": "P800", "velg": {"eldste": "P585"}}), eld_stmts)
    assert gr_eld[1].utsagn[1].mainsnak.datavalue.value.id == "Q14"

    # Moderate 3: local "[[Skien]], [[Norge]]<ref>SNL</ref>" does not trigger false mismatch; samsvar is disabled
    store.add_entity("Q1775", labels={"nb": "Skien"}, sitelinks={"nowiki": "Skien"})
    store.add_entity(
        "Q3002",
        labels={"nb": "LokalTest"},
        claims={
            "P119": [make_statement("P119", "wikibase-item", "Q1775")],
        },
    )
    store.current_qid = "Q3002"
    env_loc = ScribuntoEnv(store=store, page_title="LokalTest")
    out_loc = env_loc.invoke(
        "Modul:Infoboks/motor",
        "vis",
        args={"1": "biografi"},
        parent_args={"gravlagt": "[[Skien]], [[Norge]]<ref>Gravferdsetaten</ref>"},
    )
    assert "avviker fra Wikidata" not in out_loc
    assert "samsvarer med Wikidata" not in out_loc

    # Moderate 4: uten_ref accepts editor parameter names (født, dødsårsak, verv, innbyggere)
    nbl_ref = make_ref({"P5080": make_snak("P5080", "external-id", "RefTest_NBL")})
    store.add_entity("Q221114", labels={"nb": "lungebetennelse"})
    store.add_entity(
        "Q3003",
        labels={"nb": "UtenRefTest"},
        claims={
            "P569": [make_statement("P569", "time", "+1900-01-01", references=[nbl_ref])],
            "P570": [make_statement("P570", "time", "+1970-02-02", references=[nbl_ref])],
            "P509": [make_statement("P509", "wikibase-item", "Q221114", references=[nbl_ref])],
        },
    )
    store.current_qid = "Q3003"
    env_ur = ScribuntoEnv(store=store, page_title="UtenRefTest")
    out_ur = env_ur.invoke(
        "Modul:Infoboks/motor",
        "vis",
        args={"1": "biografi"},
        parent_args={"uten_ref": "født, dødsårsak"},
    )
    cite_ur = env_ur.render_page(out_ur + "\n== Referanser ==\n{{Referanser}}")
    # Only P570 kept its footnote; P569 and P509 suppressed via editor param names
    assert len(cite_ur.entries) == 1
    assert len(cite_ur.entries[0].backlinks) == 1

    # Moderate 5: local født / død drives categories instead of overridden Wikidata dates
    env_cat = ScribuntoEnv(store=store, page_title="UtenRefTest")
    out_cat = env_cat.invoke(
        "Modul:Infoboks/motor",
        "vis",
        args={"1": "biografi"},
        parent_args={"født": "2. mai 1901", "død": "3. juni 1971"},
    )
    assert "[[Kategori:Fødsler i 1901]]" in out_cat
    assert "[[Kategori:Dødsfall i 1971]]" in out_cat
    assert "[[Kategori:Dødsfall 3. juni]]" in out_cat
    assert "1900" not in out_cat
    assert "1970" not in out_cat

    # Moderate 6: Kommune P131 Fylke ignores former counties with P582
    store.add_entity("Q50625", labels={"nb": "Viken"}, sitelinks={"nowiki": "Viken (fylke)"})
    store.add_entity("Q50615", labels={"nb": "Akershus"}, sitelinks={"nowiki": "Akershus"})
    store.add_entity(
        "Q3004",
        labels={"nb": "Bærum"},
        claims={
            "P131": [
                make_statement("P131", "wikibase-item", "Q50625", qualifiers={"P582": make_snak("P582", "time", "+2023-12-31")}),
                make_statement("P131", "wikibase-item", "Q50615"),
            ]
        },
    )
    store.current_qid = "Q3004"
    env_kom = ScribuntoEnv(store=store, page_title="Bærum")
    out_kom = env_kom.invoke("Modul:Infoboks/motor", "vis", args={"1": "norsk_kommune"}, parent_args={})
    assert "Akershus" in out_kom
    assert "Viken" not in out_kom

    # Moderate 7: F.areal checks unit QID rather than blindly adding km²
    formater = env_kom.lua.globals().require("Modul:WikidataKjerne/formater")
    s_km2 = env_kom.to_lua(make_statement("P2046", "quantity", 100, unit="http://www.wikidata.org/entity/Q712226"))
    s_ha = env_kom.to_lua(make_statement("P2046", "quantity", 25, unit="http://www.wikidata.org/entity/Q35852"))
    s_nounit = env_kom.to_lua(make_statement("P2046", "quantity", 10, unit="1"))
    assert formater.formaterUtsagn(s_km2, "areal").tekst == "100 km²"
    assert formater.formaterUtsagn(s_ha, "areal").tekst == "25 ha"
    assert formater.formaterUtsagn(s_nounit, "areal").tekst == "10"

    # Minor 1: F.dato respects datoLenke = False
    dato = env_kom.lua.globals().require("Modul:WikidataKjerne/dato")
    s_date = env_kom.to_lua(make_statement("P571", "time", "+2011-07-22", precision=11))
    assert formater.formaterUtsagn(s_date, "dato", env_kom.to_lua({"datoLenke": False})).tekst == "22. juli 2011"

    # Minor 3: Century precision follows Wikibase's ceil(year/100): +1900 and +1801 = 19th century (1801–1900)
    # ≈ «1800-tallet»; +1800 = 18th century (1701–1800) ≈ «1700-tallet»
    assert dato.formaterTid(env_kom.to_lua({"time": "+1900-00-00T00:00:00Z", "precision": 7})) == "1800-tallet"
    assert dato.formaterTid(env_kom.to_lua({"time": "+1801-00-00T00:00:00Z", "precision": 7})) == "1800-tallet"
    assert dato.formaterTid(env_kom.to_lua({"time": "+1800-00-00T00:00:00Z", "precision": 7})) == "1700-tallet"

    # Minor 4: finnBesteAutoritet deterministic tie-breaking respects snaks-order
    kilde = env_kom.lua.globals().require("Modul:WikidataKjerne/kilde")
    tie_ref = make_ref(
        {
            "P227": make_snak("P227", "external-id", "111"),
            "P244": make_snak("P244", "external-id", "222"),
        }
    )
    tie_ref["snaks-order"] = ["P244", "P227"]
    res_tie = kilde.byggSitat(env_kom.to_lua(tie_ref), env_kom.to_lua({"qid": "Q3004", "pid": "P571"}))
    assert "id.loc.gov/authorities/222" in res_tie.sitat

    # Minor 5: Befolkning TemplateData has no bogus P1082 -> format mapping
    assert "maps" not in PROSE_TEMPLATEDATA["Befolkning"]
    bef_wikitext = (ROOT / "wiki" / "Mal" / "Befolkning.wikitext").read_text(encoding="utf-8")
    m_td = TEMPLATEDATA_RE.search(bef_wikitext)
    assert "maps" not in json.loads(m_td.group(1))


def test_audit_mul_labels_and_norwegian_sitelink_never_pipes_foreign_label():
    store = WikibaseStore(current_qid="Q5001")
    store.add_entity("Q585", labels={"mul": "Oslo"}, sitelinks={"nowiki": "Oslo"})
    store.add_entity("Q5002", labels={"en": "Harvard University"}, sitelinks={"nowiki": "Harvard University (andre)"})
    store.add_entity("Q5003", labels={"en": "Unlinked Foreign Institute"})
    env = ScribuntoEnv(store=store, page_title="Test")
    kjerne = env.lua.globals().require("Modul:WikidataKjerne")

    # mul label is not wrapped in <span lang="mul">
    assert kjerne.hentEtikett("Q585") == "Oslo"
    assert kjerne.hentLenke("Q585") == "[[Oslo]]"

    # When nowiki article exists, foreign-only WD label does NOT override link display with <span lang="en">
    assert kjerne.hentLenke("Q5002") == "[[Harvard University (andre)|Harvard University]]"
    # Unlinked foreign-only entity still keeps <span lang="en">
    assert kjerne.hentLenke("Q5003") == '<span lang="en">Unlinked Foreign Institute</span>'


def test_audit_periode_office_fields_and_multi_qualifiers_and_no_orphaned_headers():
    store = WikibaseStore(current_qid="Q5100")
    store.add_entity("Q10", labels={"nb": "Forgjenger 1"}, sitelinks={"nowiki": "Forgjenger 1"})
    store.add_entity("Q11", labels={"nb": "Forgjenger 2"}, sitelinks={"nowiki": "Forgjenger 2"})
    store.add_entity("Q12", labels={"nb": "Statsminister"}, sitelinks={"nowiki": "Statsminister"})
    store.add_entity(
        "Q5100",
        labels={"nb": "Politiker"},
        claims={
            "P31": [make_statement("P31", "wikibase-item", "Q5")],
            "P569": [make_statement("P569", "time", "+1965-01-01")],
            "P39": [
                make_statement(
                    "P39",
                    "wikibase-item",
                    "Q12",
                    qualifiers={
                        "P1365": [
                            make_snak("P1365", "wikibase-item", "Q10"),
                            make_snak("P1365", "wikibase-item", "Q11"),
                        ]
                    },
                )
            ],
        },
    )

    # 1. Local periode/regjering/vara/varanavn render cleanly with zero unknown-parameter categories
    env = ScribuntoEnv(store=store, page_title="Politiker")
    out_loc = env.invoke(
        "Modul:Infoboks/motor",
        "vis",
        args={"1": "person_med_verv"},
        parent_args={
            "verv2": "Finansminister",
            "periode2": "2005–2013",
            "regjering2": "Jens Stoltenbergs andre regjering",
            "vara7": "Fungerende:",
            "varanavn7": "[[Test Vara]]",
            "verv7": "Stortingsrepresentant",
            "periode7": "1993–2005",
        },
    )
    assert "2005–2013" in out_loc
    assert "Jens Stoltenbergs andre regjering" in out_loc
    assert "Fungerende" in out_loc
    assert "Test Vara" in out_loc
    assert "ukjente parametre" not in out_loc

    # 2. Multi-value P1365 shows both predecessors
    env_wd = ScribuntoEnv(store=store, page_title="Politiker")
    out_wd = env_wd.invoke("Modul:Infoboks/motor", "vis", args={"1": "person_med_verv"}, parent_args={})
    assert "[[Forgjenger 1]], [[Forgjenger 2]]" in out_wd

    # 3. Orphaned overskrift suppression: |verv=uten hides "Politiske verv"; |blokker=forfatter with no author data hides "Forfatter"
    env_ord = ScribuntoEnv(store=store, page_title="Politiker")
    out_ord = env_ord.invoke(
        "Modul:Infoboks/motor",
        "vis",
        args={"1": "person_med_verv"},
        parent_args={"verv": "uten", "blokker": "forfatter"},
    )
    assert "Politiske verv" not in out_ord
    assert "Forfatter" not in out_ord


def test_audit_cs1_book_formatting_and_list_label_dedup_and_url_sanitizer():
    store = WikibaseStore(current_qid="Q5200")
    store.add_entity(
        "Q55501",
        labels={"nb": "Store sovjetiske encyklopedi"},
        claims={
            "P123": [make_statement("P123", "wikibase-item", "Q55502")],
            "P856": [make_statement("P856", "url", "https://homepage.should.not.link/")],
            "P577": [make_statement("P577", "time", "+1969-00-00", precision=9)],
        },
    )
    store.add_entity("Q55502", labels={"nb": "Sovjetforlaget"})
    store.add_entity("Q1060", labels={"nb": "Oslo"}, sitelinks={"nowiki": "Oslo"})
    store.add_entity("Q1061", labels={"nb": "grafiker"})
    store.add_entity("Q1062", labels={"nb": "grafiker"}, sitelinks={"nowiki": "Grafiker"})

    store.add_entity(
        "Q5200",
        labels={"nb": "Kunstner"},
        claims={
            "P19": [
                make_statement(
                    "P19",
                    "wikibase-item",
                    "Q1060",
                    references=[
                        make_ref(
                            {
                                "P248": make_snak("P248", "wikibase-item", "Q55501"),
                                "P958": make_snak("P958", "string", "Artikkel"),
                                "P813": make_snak("P813", "time", "+2015-09-28", precision=11),
                            }
                        )
                    ],
                )
            ],
            "P106": [
                make_statement("P106", "wikibase-item", "Q1061"),
                make_statement("P106", "wikibase-item", "Q1062"),
            ],
        },
    )

    env = ScribuntoEnv(store=store, page_title="Kunstner")
    out = env.invoke("Modul:Infoboks/motor", "vis", args={"1": "biografi"}, parent_args={})
    cite = env.render_page(out + "\n== Referanser ==\n{{Referanser}}")

    # Authorless book citation does not start with "(1969).", omits Besøkt, omits generic P856 homepage
    ref_html = cite.references_html
    assert "(1969)." not in ref_html
    assert "Store sovjetiske encyklopedi''. Sovjetforlaget. 1969." in ref_html or "Store sovjetiske encyklopedi</em>. Sovjetforlaget. 1969." in ref_html
    assert "Besøkt" not in ref_html
    assert "homepage.should.not.link" not in ref_html

    # Duplicate label "grafiker" collapsed to the single wikilinked [[Grafiker|grafiker]] entry
    assert out.count("grafiker") == 1
    assert '<td class="ib-data">[[Grafiker|grafiker]]</td>' in out

    # F.url encodes whitespace cleanly
    formater = env.lua.globals().require("Modul:WikidataKjerne/formater")
    s_url = env.to_lua(make_statement("P856", "url", "https://example.no/my page[1]"))
    assert formater.formaterUtsagn(s_url, "url").tekst == "[https://example.no/my%20page%5B1%5D example.no/my page&#91;1&#93;]"


def test_audit_comparison_matching_local_overrides_historical_navn_and_cache_isolation():
    store = WikibaseStore(current_qid="Q5300")
    store.add_entity(
        "Q585",
        labels={"mul": "Oslo"},
        sitelinks={"nowiki": "Oslo"},
        claims={
            "P1448": [
                make_statement(
                    "P1448",
                    "monolingualtext",
                    "Kristiania",
                    language="nb",
                    qualifiers={
                        "P580": make_snak("P580", "time", "+1877-01-01", precision=11),
                        "P582": make_snak("P582", "time", "+1924-12-00", precision=10),
                    },
                )
            ]
        },
    )
    store.add_entity(
        "Q5301",
        labels={"nb": "Roma"},
        claims={
            "P1448": [
                make_statement(
                    "P1448",
                    "monolingualtext",
                    "Rom",
                    language="nb",
                    qualifiers={
                        "P580": make_snak("P580", "time", "-0753-01-01", precision=9),
                        "P582": make_snak("P582", "time", "-0010-12-31", precision=11),
                    },
                )
            ]
        },
    )
    store.add_entity("Q101", labels={"nb": "Li"})
    store.add_entity("Q102", labels={"nb": "Anne Lindboe"}, sitelinks={"nowiki": "Anne Lindboe"})
    store.add_entity(
        "Q5300",
        labels={"nb": "Testby"},
        claims={
            "P856": [make_statement("P856", "url", "https://www.oslo.kommune.no/")],
            "P6": [make_statement("P6", "wikibase-item", "Q102")],
            "P131": [make_statement("P131", "wikibase-item", "Q101")],
            "P1082": [make_statement("P1082", "quantity", 2, references=[make_ref({"P854": make_snak("P854", "url", "https://ssb.no/1")})])],
        },
    )

    # 1. URL comparison & word-boundary checks
    env = ScribuntoEnv(store=store, page_title="Testby")
    out = env.invoke(
        "Modul:Infoboks/motor",
        "vis",
        args={"1": "norsk_kommune"},
        parent_args={
            "nettsted": "https://oslo.kommune.no",
            "fylke": "Kristiansand",
            "innbyggere": "12",
            "ordfører": "Anne Lindboe",
            "ordførerparti": "Høyre",
            "ordførerår": "2023–",
            "altkart": "test.png",
        },
    )
    # nettsted matches cleanly without false ≠
    assert 'Avviker fra Wikidata: https www oslo kommune no' not in out
    # "Li" must NOT match inside "Kristiansand"
    assert "Avviker fra Wikidata: li" in out
    # Political leader party/year and ignorerParametre work cleanly
    assert "Anne Lindboe (Høyre, 2023–)" in out
    assert "ukjente parametre" not in out

    # 2. navn.lua BCE & month-precision end-date
    navn = env.lua.globals().require("Modul:WikidataKjerne/navn")
    kjerne = env.lua.globals().require("Modul:WikidataKjerne")
    dato = env.lua.globals().require("Modul:WikidataKjerne/dato")
    # +1924-12-15 falls inside month-precision P582 = +1924-12
    n_dec, amb_dec = navn.navnPaa(
        "Q585",
        navn.referansedato(env.to_lua(["P570"]), None, None, kjerne, env.to_lua({"time": "+1924-12-15T00:00:00Z", "precision": 11})),
        kjerne,
    )
    assert n_dec == "Kristiania"
    assert amb_dec is False
    # 44 f.Kr. falls inside -0753..-0010
    n_bce, amb_bce = navn.navnPaa(
        "Q5301",
        navn.referansedato(env.to_lua(["P570"]), None, None, kjerne, env.to_lua({"time": "-0044-03-15T00:00:00Z", "precision": 11})),
        kjerne,
    )
    assert n_bce == "Rom"
    assert amb_bce is False
    assert dato.lokalTilTidVerdi("12. desember 1863").time == "+1863-12-12T00:00:00Z"

    # 3. Composite Født/Død partial overrides & death age
    store.add_entity("Q5400", labels={"nb": "OverskrevetPerson"}, claims={
        "P569": [make_statement("P569", "time", "+1900-01-01")],
        "P570": [make_statement("P570", "time", "+1980-05-01")],
        "P19": [make_statement("P19", "wikibase-item", "Q585")],
        "P509": [make_statement("P509", "wikibase-item", "Q101")],
    })
    store.current_qid = "Q5400"
    # Local født=1910-year-only suppresses stale Wikidata-based "(80 år)" death age; |død=uten suppresses WD P509
    env_p = ScribuntoEnv(store=store, page_title="OverskrevetPerson")
    out_p = env_p.invoke("Modul:Infoboks/motor", "vis", args={"1": "biografi"}, parent_args={"født": "1910", "død": "uten"})
    assert "80 år" not in out_p
    assert ">Li<" not in out_p
    # |født=uten + |fsted=Skien still shows Skien
    out_fsted = env_p.invoke("Modul:Infoboks/motor", "vis", args={"1": "biografi"}, parent_args={"født": "uten", "fsted": "Skien"})
    assert "Skien" in out_fsted
    assert "1900" not in out_fsted

    # 4. Empty |blokker="" in parent_args does not clobber frame.args.blokker; P2096 'no' fallback
    store.add_entity("Q5401", labels={"nb": "BildePerson"}, claims={
        "P18": [make_statement("P18", "commonsMedia", "Test.jpg", qualifiers={"P2096": make_snak("P2096", "monolingualtext", "Norsk bildetekst", language="no")})],
        "P136": [make_statement("P136", "wikibase-item", "Q101")],
    })
    store.current_qid = "Q5401"
    env_b = ScribuntoEnv(store=store, page_title="BildePerson")
    out_b = env_b.invoke("Modul:Infoboks/motor", "vis", args={"1": "biografi", "blokker": "forfatter"}, parent_args={"blokker": ""})
    assert "Norsk bildetekst" in out_b
    assert "Sjanger" in out_b

    # 5. Per-#invoke cache isolation in ScribuntoEnv
    store.add_entity("Q5401", labels={"nb": "OppdatertNavn"})
    out_b2 = env_b.invoke("Modul:Infoboks/motor", "vis", args={"1": "biografi"}, parent_args={})
    assert "OppdatertNavn" in out_b2


def test_scribunto_crash_fixes_percent_gsub_formatnum_and_pcall_uri():
    store = WikibaseStore(current_qid="Q6001")
    store.add_entity("Q746368", labels={"nb": "Store norske leksikon"})
    store.add_entity("Q2367019", labels={"nb": "Statistisk sentralbyrå"})
    # SNL ID with æ/ø/å -> urlEncodeId produces %C3%B8 (previously crashed string.gsub!)
    snl_bjornson = make_ref(
        {
            "P4342": make_snak("P4342", "external-id", "Bjørnstjerne_Bjørnson"),
            "P958": make_snak("P958", "string", "50% avsnitt"),
        }
    )
    bad_uri_ref = make_ref({"P854": make_snak("P854", "url", "https://example.no/broken %ZZ [path]")})
    bad_wiki_ref = make_ref({"P854": make_snak("P854", "url", "https://en.wikipedia.org/wiki/Bad URL %ZZ")})
    ssb_ref = make_ref({"P248": make_snak("P248", "wikibase-item", "Q2367019")})

    store.add_entity(
        "Q6001",
        labels={"nb": "Bjørnstjerne Bjørnson"},
        claims={
            "P569": [make_statement("P569", "time", "+1832-12-08", references=[bad_uri_ref, snl_bjornson])],
            "P570": [make_statement("P570", "time", "+1910-04-26", references=[bad_wiki_ref])],
        },
    )
    store.add_entity(
        "Q6002",
        labels={"nb": "TallKommune"},
        claims={
            "P1082": [
                # Undated total vs dated urban sub-population (P518) vs dated total population
                make_statement("P1082", "quantity", 99999),
                make_statement(
                    "P1082",
                    "quantity",
                    12345,
                    qualifiers={
                        "P585": make_snak("P585", "time", "+2026-01-01", precision=11),
                        "P518": make_snak("P518", "wikibase-item", "Q15284"),
                    },
                    references=[ssb_ref],
                ),
                make_statement(
                    "P1082",
                    "quantity",
                    717710,
                    qualifiers={"P585": make_snak("P585", "time", "+2025-01-01", precision=11)},
                    references=[ssb_ref],
                ),
            ],
            "P2046": [
                make_statement(
                    "P2046",
                    "quantity",
                    454.12,
                    unit="http://www.wikidata.org/entity/Q712226",
                    references=[ssb_ref],
                )
            ],
        },
    )

    env = ScribuntoEnv(store=store, page_title="Bjørnstjerne Bjørnson", existing_pages={"8. desember 1832"})
    # 1. % in SNL URL, % in P958 avsnitt, and % in unknown param warning never crash gsub
    out = env.invoke("Modul:Infoboks/motor", "vis", args={"1": "forfatter"}, parent_args={"bredde%": "100%"})
    cite = env.render_page(out + "\n== Referanser ==\n{{Referanser}}")
    assert "Bj%C3%B8rnstjerne_Bj%C3%B8rnson" in cite.references_html
    assert "50% avsnitt" in cite.references_html
    assert "Sider med ukjente parametre i Infoboks forfatter|bredde%" in out
    assert any("bredde%" in w for w in env.warnings)

    # 2. Raw mw.uri.new raises on malformed URIs, while kilde handles them safely & still rejects Wikipedia URLs
    mw_uri_new = env.lua.globals().mw.uri.new
    with pytest.raises(Exception, match="Malformed URI"):
        mw_uri_new("https://example.no/broken %ZZ")
    kilde = env.lua.globals().require("Modul:WikidataKjerne/kilde")
    assert kilde.beregnScore(env.to_lua(bad_uri_ref)) is not None
    assert kilde.beregnScore(env.to_lua(bad_wiki_ref)) is None

    # 3. P518 sub-population excluded, dated > undated, formatNum works on int & float quantities
    store.current_qid = "Q6002"
    env_k = ScribuntoEnv(store=store, page_title="TallKommune", current_date=(2026, 12, 17))
    out_k = env_k.invoke("Modul:Infoboks/motor", "vis", args={"1": "norsk_kommune"}, parent_args={})
    assert "717\u00a0710 (2025)" in out_k
    assert "12\u00a0345" not in out_k
    assert "99\u00a0999" not in out_k
    assert "454,12 km²" in out_k
    bef_out = env_k.invoke("Modul:Befolkning", "vis", args={}, parent_args={})
    assert "717\u00a0710 (2025)" in bef_out

    # 4. UTF-8 storForbokstav and cached/pcall spesifikk_hvis_finnes
    dato = env.lua.globals().require("Modul:WikidataKjerne/dato")
    t_obj = env.to_lua({"time": "+1832-12-08T00:00:00Z", "precision": 11})
    assert dato.formaterTid(t_obj, env.to_lua({"lenke": "spesifikk_hvis_finnes"})) == "[[8. desember 1832]]"
    # Force mw.title.new error -> pcall falls back cleanly to unlinked date
    t_bad = env.to_lua({"time": "+1833-01-01T00:00:00Z", "precision": 11})
    env.lua.execute("mw.title.new = function() error('expensive limit reached') end")
    assert dato.formaterTid(t_bad, env.to_lua({"lenke": "spesifikk_hvis_finnes"})) == "1. januar 1833"


def test_er_levende_person_edge_cases():
    store = WikibaseStore(current_qid="Q6100")
    nbl_ref = make_ref({"P5080": make_snak("P5080", "external-id", "Levende_NBL")})
    # Q6100: human with NO P569 and NO P570 -> BLP=true for sourcing, but NO Levende personer cat without birth date
    store.add_entity("Q6100", labels={"nb": "UtenFoedselsdato"}, claims={"P31": [make_statement("P31", "wikibase-item", "Q5")]})
    # Q6101: human with P1317 floruit 1500 and no P569 -> dead (BLP=false)
    store.add_entity(
        "Q6101",
        labels={"nb": "Floruit1500"},
        claims={
            "P31": [make_statement("P31", "wikibase-item", "Q5")],
            "P1317": [make_statement("P1317", "time", "+1500-01-01", precision=9)],
        },
    )
    # Q6102: human with unsourced 1800 in stmts[1] and sourced 1980 in stmts[2], plus false P570 overridden by |død=uten
    store.add_entity(
        "Q6102",
        labels={"nb": "FlerP569"},
        claims={
            "P31": [make_statement("P31", "wikibase-item", "Q5")],
            "P569": [
                make_statement("P569", "time", "+1800-01-01"),
                make_statement("P569", "time", "+1980-05-01", references=[nbl_ref]),
            ],
            "P570": [make_statement("P570", "time", "+2020-01-01")],
        },
    )

    env = ScribuntoEnv(store=store, page_title="UtenFoedselsdato", current_date=(2026, 12, 17))
    kjerne = env.lua.globals().require("Modul:WikidataKjerne")
    assert kjerne.erLevendePerson("Q6100") is True
    assert kjerne.erLevendePerson("Q6101") is False
    # |død=uten only hides the field: a death date on Wikidata still means the person is dead
    assert kjerne.erLevendePerson("Q6102", env.to_lua({"død": "uten"})) is False
    # Sourced 1980 birth date wins over unsourced 1800 when there is no death information
    store.add_entity(
        "Q6103",
        labels={"nb": "FlerP569UtenDoed"},
        claims={
            "P31": [make_statement("P31", "wikibase-item", "Q5")],
            "P569": [
                make_statement("P569", "time", "+1800-01-01"),
                make_statement("P569", "time", "+1980-05-01", references=[nbl_ref]),
            ],
        },
    )
    assert kjerne.erLevendePerson("Q6103") is True
    out_no_bday = env.invoke("Modul:Infoboks/motor", "vis", args={"1": "biografi"}, parent_args={})
    assert "[[Kategori:Levende personer]]" not in out_no_bday
