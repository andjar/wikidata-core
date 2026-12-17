"""End-to-end tests for Modul:WikidataKjerne/kilde and Extension:Cite == Referanser == integration."""

from __future__ import annotations

from harness.fixtures import make_ref, make_snak, make_statement
from harness.scribunto import ScribuntoEnv, WikibaseStore, from_lua


def test_anti_circularity_and_viaf_exclusion():
    store = WikibaseStore(current_qid="Q1")
    env = ScribuntoEnv(store=store)
    kilde = env.lua.globals().require("Modul:WikidataKjerne/kilde")

    excluded_cases = [
        make_ref({"P143": make_snak("P143", "wikibase-item", "Q191769")}),  # imported from nowiki
        make_ref({"P4656": make_snak("P4656", "url", "https://no.wikipedia.org/wiki/Test")}),
        make_ref({"P887": make_snak("P887", "wikibase-item", "Q123")}),
        make_ref({"P3452": make_snak("P3452", "wikibase-item", "Q123")}),
        make_ref({"P854": make_snak("P854", "url", "https://en.wikipedia.org/wiki/Edvard_Munch")}),
        make_ref({"P854": make_snak("P854", "url", "https://www.wikidata.org/wiki/Q41406")}),
        make_ref({"P248": make_snak("P248", "wikibase-item", "Q54919"), "P214": make_snak("P214", "external-id", "12345")}),
    ]
    for ref in excluded_cases:
        stmt = env.to_lua(make_statement("P569", "time", "+1863-12-12", references=[ref]))
        assert kilde.harGyldigKilde(stmt) is False


def _seed_common_sources(store: WikibaseStore) -> None:
    """Seed Wikidata Property (P1630/P9073) and work items used across citation tests."""
    store.add_entity("Q746368", labels={"nb": "Store norske leksikon"})
    store.add_entity("Q1563206", labels={"nb": "Norsk biografisk leksikon"})
    store.add_entity("Q2367019", labels={"nb": "Statistisk sentralbyrå"})
    store.add_entity("Q36578", labels={"nb": "Gemeinsame Normdatei"})
    store.add_entity("Q19595382", labels={"en": "Wikidata property for authority control"})
    store.add_entity(
        "P4342",
        labels={"nb": "Store norske leksikon-ID"},
        claims={
            "P1630": [make_statement("P1630", "string", "https://snl.no/$1")],
            "P9073": [make_statement("P9073", "wikibase-item", "Q746368")],
        },
    )
    store.add_entity(
        "P5080",
        labels={"nb": "Norsk biografisk leksikon-ID"},
        claims={
            "P1630": [make_statement("P1630", "string", "https://nbl.snl.no/$1")],
            "P9073": [make_statement("P9073", "wikibase-item", "Q1563206")],
        },
    )
    store.add_entity(
        "P227",
        labels={"de": "GND-ID"},
        claims={
            "P31": [make_statement("P31", "wikibase-item", "Q19595382")],
            "P1630": [make_statement("P1630", "string", "https://d-nb.info/gnd/$1")],
            "P9073": [make_statement("P9073", "wikibase-item", "Q36578")],
        },
    )


def test_scoring_priority_and_four_tier_synthesis():
    store = WikibaseStore(current_qid="Q41406")
    _seed_common_sources(store)
    store.add_entity("Q41406", labels={"nb": "Edvard Munch"})
    store.add_entity(
        "Q55555",
        labels={"nb": "Kunsthistorisk oppslagsverk"},
        claims={
            "P2093": [make_statement("P2093", "string", "Ola Nordmann")],
            "P577": [make_statement("P577", "time", "+2018-01-01", precision=9)],
            "P212": [make_statement("P212", "string", "978-82-00-00001-0")],
        },
    )
    env = ScribuntoEnv(store=store)
    kilde = env.lua.globals().require("Modul:WikidataKjerne/kilde")

    # Bare untitled URL vs GND catalog vs Norwegian SNL external-ID -> SNL wins
    ref_bare = make_ref({"P854": make_snak("P854", "url", "https://random-blog.com/munch")})
    ref_gnd = make_ref({"P227": make_snak("P227", "external-id", "118585738")})
    ref_snl = make_ref({"P4342": make_snak("P4342", "external-id", "Edvard_Munch")})

    stmt = env.to_lua(make_statement("P569", "time", "+1863-12-12", references=[ref_bare, ref_gnd, ref_snl]))
    chosen = kilde.velgKilder(stmt, 1)
    assert len(chosen) == 1
    assert chosen[1].snaks.P4342 is not None

    # Tier 1 with dirty title characters & archive & non-Norwegian language
    ref_dirty = make_ref(
        {
            "P854": make_snak("P854", "url", "https://example.org/munch"),
            "P1476": make_snak("P1476", "monolingualtext", "Munch | [Bio]\nLine2", language="en"),
            "P1065": make_snak("P1065", "url", "https://web.archive.org/web/2025/https://example.org/munch"),
            "P2960": make_snak("P2960", "time", "+2025-05-01", precision=11),
            "P813": make_snak("P813", "time", "+2025-12-13", precision=11),
        }
    )
    res1 = kilde.byggSitat(env.to_lua(ref_dirty), env.to_lua({"qid": "Q41406", "pid": "P569", "subjektEtikett": "Edvard Munch"}))
    assert "&#124;" in res1.sitat
    assert "&#91;Bio&#93;" in res1.sitat
    assert "(på engelsk)" in res1.sitat
    assert "Arkivert fra originalen 1. mai 2025" in res1.sitat
    assert "Besøkt 13. desember 2025" in res1.sitat
    assert 'class="Z3988"' in res1.sitat
    assert "[[d:Q41406#P569|Wikidata]]" in res1.sitat

    # Tier 2: SNL external ID uses cached P4342 metadata (no repeat property fetch on second call)
    res2 = kilde.byggSitat(env.to_lua(ref_snl), env.to_lua({"qid": "Q41406", "pid": "P569", "subjektEtikett": "Edvard Munch"}))
    assert "https://snl.no/Edvard_Munch" in res2.sitat
    assert "Store norske leksikon" in res2.sitat
    calls_before = store.wikibase_calls
    res2_again = kilde.byggSitat(env.to_lua(ref_snl), env.to_lua({"qid": "Q41406", "pid": "P569", "subjektEtikett": "Edvard Munch"}))
    assert store.wikibase_calls == calls_before
    assert res2_again.sitat == res2.sitat

    # Tier 3: Bibliographic work Q55555 + P304 page via narrow getBestStatements (no getEntity)
    ref_book = make_ref(
        {
            "P248": make_snak("P248", "wikibase-item", "Q55555"),
            "P304": make_snak("P304", "string", "42–45"),
        }
    )
    res3 = kilde.byggSitat(env.to_lua(ref_book), env.to_lua({"qid": "Q41406", "pid": "P569"}))
    assert "Ola Nordmann" in res3.sitat
    assert "s. 42–45" in res3.sitat
    assert "ISBN 978-82-00-00001-0" in res3.sitat
    assert ("Q55555", "X") not in store.entity_usage


def test_p813_canonicalization_composite_merge_and_overflow_omission():
    store = WikibaseStore(current_qid="Q41406")
    _seed_common_sources(store)
    store.add_entity("Q49542", labels={"nb": "Løten"}, sitelinks={"nowiki": "Løten"})
    store.add_entity("Q585", labels={"nb": "Oslo"}, sitelinks={"nowiki": "Oslo"})
    for i in range(1, 9):
        store.add_entity(f"Q90{i}", labels={"nb": f"Pris {i}"}, sitelinks={"nowiki": f"Pris {i}"})

    nbl_ref_1 = make_ref(
        {
            "P854": make_snak("P854", "url", "https://nbl.snl.no/Edvard_Munch"),
            "P1476": make_snak("P1476", "monolingualtext", "Edvard Munch", language="nb"),
            "P248": make_snak("P248", "wikibase-item", "Q1563206"),
            "P813": make_snak("P813", "time", "+2023-05-01", precision=11),
        }
    )
    # Same URL, slightly newer P813 retrieval date
    nbl_ref_2 = make_ref(
        {
            "P854": make_snak("P854", "url", "https://nbl.snl.no/Edvard_Munch"),
            "P1476": make_snak("P1476", "monolingualtext", "Edvard Munch", language="nb"),
            "P248": make_snak("P248", "wikibase-item", "Q1563206"),
            "P813": make_snak("P813", "time", "+2025-01-12", precision=11),
        }
    )

    awards = []
    for i in range(1, 9):
        awards.append(
            make_statement(
                "P166",
                "wikibase-item",
                f"Q90{i}",
                qualifiers={"P585": make_snak("P585", "time", f"+19{30-i:02d}-01-01", precision=9)},
                references=[
                    make_ref(
                        {
                            "P854": make_snak("P854", "url", f"https://example.no/award/{i}"),
                            "P1476": make_snak("P1476", "monolingualtext", f"Pris {i} kilde", language="nb"),
                        }
                    )
                ],
            )
        )

    store.add_entity(
        "Q41406",
        labels={"nb": "Edvard Munch"},
        claims={
            "P569": [make_statement("P569", "time", "+1863-12-12", references=[nbl_ref_1])],
            "P19": [make_statement("P19", "wikibase-item", "Q49542", references=[nbl_ref_2])],
            "P570": [make_statement("P570", "time", "+1944-01-23", references=[nbl_ref_2])],
            "P20": [make_statement("P20", "wikibase-item", "Q585", references=[nbl_ref_2])],
            "P166": awards,
        },
    )

    env = ScribuntoEnv(store=store, page_title="Edvard Munch")
    box = env.invoke("Modul:Infoboks/motor", "vis", args={"1": "biografi"}, parent_args={})
    cite = env.render_page(box + "\n== Referanser ==\n{{Referanser}}")

    # Composite Født collapses identical canonical NBL ref into a single [1] at the end
    assert "12. desember 1863 i [[Løten]]<sup" in cite.html
    # All 4 birth/death claims merge into 1 NBL footnote + 5 visible award footnotes = 6 total!
    assert len(cite.entries) == 6
    # Collapsed awards 6, 7, 8 emitted ZERO footnotes
    assert "Pris 6 kilde" not in cite.references_html
    assert "Pris 7 kilde" not in cite.references_html
    assert "Pris 8 kilde" not in cite.references_html
    assert "og 3 til" in cite.html


def test_kommune_and_inline_befolkning_share_one_ssb_footnote():
    store = WikibaseStore(current_qid="Q585")
    _seed_common_sources(store)
    ssb_ref = make_ref(
        {
            "P248": make_snak("P248", "wikibase-item", "Q2367019"),
            "P854": make_snak("P854", "url", "https://www.ssb.no/befolkning/folketall"),
            "P1476": make_snak("P1476", "monolingualtext", "Befolkning, 1. januar 2025", language="nb"),
            "P813": make_snak("P813", "time", "+2025-03-01", precision=11),
        }
    )
    store.add_entity(
        "Q585",
        labels={"nb": "Oslo"},
        claims={
            "P1082": [
                make_statement(
                    "P1082",
                    "quantity",
                    724290,
                    qualifiers={"P585": make_snak("P585", "time", "+2025-01-01", precision=11)},
                    references=[ssb_ref],
                )
            ]
        },
    )

    env = ScribuntoEnv(store=store, page_title="Oslo", current_date=(2026, 12, 16))
    box = env.invoke("Modul:Infoboks/motor", "vis", args={"1": "norsk_kommune"}, parent_args={})
    prose1 = env.invoke("Modul:Befolkning", "vis", args={}, parent_args={})
    prose2 = (
        "Kommunen hadde "
        + env.invoke("Modul:Befolkning", "vis", args={}, parent_args={"format": "tall", "ref": "nei"})
        + " innbyggere per 1. januar 2025."
        + env.invoke("Modul:Befolkning", "kilde", args={"1": "P1082"}, parent_args={})
    )
    page = f'{box}\n\nOslo har {prose1} innbyggere. {prose2}<ref name="lokal">SSB tabell 07459</ref>\n\n== Referanser ==\n{{{{Referanser}}}}'
    cite = env.render_page(page)

    # One shared SSB footnote (^ a b c) + 1 local footnote
    assert len(cite.entries) == 2
    assert len(cite.entries[0].backlinks) == 3
    assert "724\u00a0290 (2025)" in cite.html
    assert "Befolkning, 1. januar 2025" in cite.references_html
    assert "SSB tabell 07459" in cite.references_html


def test_local_override_and_reference_suppression_flags():
    store = WikibaseStore(current_qid="Q41406")
    ref_nbl = make_ref({"P4342": make_snak("P4342", "external-id", "Edvard_Munch")})
    store.add_entity(
        "Q41406",
        labels={"nb": "Edvard Munch"},
        claims={
            "P569": [make_statement("P569", "time", "+1863-12-12", references=[ref_nbl])],
            "P570": [make_statement("P570", "time", "+1944-01-23", references=[ref_nbl])],
        },
    )

    # Local født must NOT inherit Wikidata ref; uten_ref=dod suppresses P570 ref
    env = ScribuntoEnv(store=store, page_title="Edvard Munch")
    out = env.invoke(
        "Modul:Infoboks/motor",
        "vis",
        args={"1": "biografi"},
        parent_args={"født": "12. desember 1863 (lokal)", "uten_ref": "dod"},
    )
    cite = env.render_page(out + "\n== Referanser ==\n{{Referanser}}")
    assert "12. desember 1863 (lokal)" in cite.html
    assert len(cite.entries) == 0

    # referanser=nei suppresses all Wikidata refs
    env2 = ScribuntoEnv(store=store, page_title="Edvard Munch")
    out2 = env2.invoke("Modul:Infoboks/motor", "vis", args={"1": "biografi"}, parent_args={"referanser": "nei"})
    cite2 = env2.render_page(out2)
    assert len(cite2.entries) == 0


def test_multi_qid_same_p248_never_collides_and_offline_demo_renders():
    from tools.compare_nowiki import build_offline_demo_samples, render_article_sample

    store = WikibaseStore(current_qid="Q585")
    _seed_common_sources(store)
    snl_ref = make_ref({"P248": make_snak("P248", "wikibase-item", "Q746368")})
    store.add_entity(
        "Q585",
        labels={"nb": "Oslo"},
        claims={"P1082": [make_statement("P1082", "quantity", 724290, references=[snl_ref])]},
    )
    store.add_entity(
        "Q57912",
        labels={"nb": "Bergen"},
        claims={"P1082": [make_statement("P1082", "quantity", 291940, references=[snl_ref])]},
    )
    env = ScribuntoEnv(store=store, page_title="Norske byer")
    t1 = env.invoke("Modul:Befolkning", "vis", args={}, parent_args={"qid": "Q585"})
    t2 = env.invoke("Modul:Befolkning", "vis", args={}, parent_args={"qid": "Q57912"})
    cite = env.render_page(f"Oslo: {t1}; Bergen: {t2}.\n== Referanser ==\n{{{{Referanser}}}}")
    assert len(cite.entries) == 2

    demos = build_offline_demo_samples()
    rendered = [render_article_sample(d) for d in demos]
    assert len(rendered) == 3
    assert all("table" in r["html"] for r in rendered)
    fjellrev = next(r for r in rendered if r["title"] == "Fjellrev")
    assert '<img src="https://upload.wikimedia.org/wikipedia/commons/' in fjellrev["html"]
    assert "Status_iucn3.1_reg-CR-no.svg" in fjellrev["html"]
    assert "Status_iucn3.1_reg-LC-no.svg" in fjellrev["html"]


def test_arbitrary_unconfigured_external_id_property_synthesizes_from_wikidata():
    """Any brand-new Wikidata external-ID property works automatically via P1630 + P9073."""
    store = WikibaseStore(current_qid="Q42")
    store.add_entity("Q12345", labels={"nb": "Digitalarkivet"}, claims={"P123": [make_statement("P123", "wikibase-item", "Q12346")]})
    store.add_entity("Q12346", labels={"nb": "Arkivverket"})
    store.add_entity(
        "P98765",
        labels={"nb": "Digitalarkivet person-ID"},
        claims={
            "P1630": [make_statement("P1630", "string", "https://www.digitalarkivet.no/view/$1")],
            "P9073": [make_statement("P9073", "wikibase-item", "Q12345")],
        },
    )
    store.add_entity(
        "Q42",
        labels={"nb": "Testperson"},
        claims={
            "P569": [
                make_statement(
                    "P569",
                    "time",
                    "+1890-01-01",
                    references=[make_ref({"P98765": make_snak("P98765", "external-id", "pf01036392000001")})],
                )
            ]
        },
    )

    env = ScribuntoEnv(store=store, page_title="Testperson")
    out = env.invoke("Modul:Infoboks/motor", "vis", args={"1": "biografi"}, parent_args={})
    cite = env.render_page(out + "\n== Referanser ==\n{{Referanser}}")
    assert len(cite.entries) == 1
    assert "https://www.digitalarkivet.no/view/pf01036392000001" in cite.references_html
    assert "Digitalarkivet" in cite.references_html
    assert "Arkivverket" in cite.references_html


def test_unlabeled_place_never_leaks_orphaned_empty_canonical_ref():
    """Regression: if P20 place lacks a label, it must not emit/register a canonical ref that gets dropped."""
    store = WikibaseStore(current_qid="Q41406")
    _seed_common_sources(store)
    gnd_ref = make_ref({"P227": make_snak("P227", "external-id", "118585738")})
    store.add_entity("Q1028181", labels={"nb": "kunstmaler"})
    # Deliberately omit entity Q999888 (no label) for P20
    store.add_entity(
        "Q41406",
        labels={"nb": "Edvard Munch"},
        claims={
            "P570": [make_statement("P570", "time", "+1944-01-23")],
            "P20": [make_statement("P20", "wikibase-item", "Q999888", references=[gnd_ref])],
            "P106": [make_statement("P106", "wikibase-item", "Q1028181", references=[gnd_ref])],
        },
    )
    env = ScribuntoEnv(store=store, page_title="Edvard Munch")
    out = env.invoke("Modul:Infoboks/motor", "vis", args={"1": "biografi"}, parent_args={})
    cite = env.render_page(out + "\n== Referanser ==\n{{Referanser}}")
    assert len(cite.entries) == 1
    assert "Gemeinsame Normdatei" in cite.references_html


def test_conflicting_values_with_different_sources_and_modes():
    store = WikibaseStore(current_qid="Q777")
    _seed_common_sources(store)
    nbl_ref = make_ref({"P5080": make_snak("P5080", "external-id", "Person_NBL")})
    snl_ref = make_ref({"P4342": make_snak("P4342", "external-id", "Person_SNL")})
    gnd_ref = make_ref({"P227": make_snak("P227", "external-id", "999999999")})
    ssb_ref = make_ref({"P248": make_snak("P248", "wikibase-item", "Q2367019")})
    blog_ref = make_ref({"P854": make_snak("P854", "url", "https://random-blog.com/pop")})

    store.add_entity("Q10", labels={"nb": "Alternativ A"}, sitelinks={"nowiki": "Alternativ A"})
    store.add_entity("Q20", labels={"nb": "Alternativ B"}, sitelinks={"nowiki": "Alternativ B"})
    store.add_entity(
        "Q777",
        labels={"nb": "Konfliktperson"},
        claims={
            # 1. Unsourced date stored first, NBL-sourced date stored second -> sourced wins + conflict category
            "P569": [
                make_statement("P569", "time", "+1900-01-02"),
                make_statement("P569", "time", "+1900-01-01", references=[nbl_ref]),
            ],
            # 2. Same value asserted twice with GND then SNL -> SNL wins, NO conflict category on P570 alone
            "P570": [
                make_statement("P570", "time", "+1980-05-05", references=[gnd_ref]),
                make_statement("P570", "time", "+1980-05-05", references=[snl_ref]),
            ],
            # 3. Equal-date P1082 conflict: blog stored first, SSB stored second -> SSB wins
            "P1082": [
                make_statement(
                    "P1082",
                    "quantity",
                    1000,
                    qualifiers={"P585": make_snak("P585", "time", "+2025-01-01", precision=11)},
                    references=[blog_ref],
                ),
                make_statement(
                    "P1082",
                    "quantity",
                    1234,
                    qualifiers={"P585": make_snak("P585", "time", "+2025-01-01", precision=11)},
                    references=[ssb_ref],
                ),
            ],
        },
    )

    env = ScribuntoEnv(store=store, page_title="Konfliktperson")
    out = env.invoke("Modul:Infoboks/motor", "vis", args={"1": "biografi"}, parent_args={})
    cite = env.render_page(out + "\n== Referanser ==\n{{Referanser}}")
    assert "1. januar 1900" in cite.html
    assert "2. januar 1900" not in cite.html
    assert "Norsk biografisk leksikon" in cite.references_html
    assert "Store norske leksikon" in cite.references_html
    assert "Gemeinsame Normdatei" not in cite.references_html
    assert "Artikler med motstridende opplysninger på Wikidata" in out

    # Identical value with two different sources must NOT flag conflict
    store_same = WikibaseStore(current_qid="Q778")
    _seed_common_sources(store_same)
    store_same.add_entity(
        "Q778",
        labels={"nb": "SammeVerdi"},
        claims={
            "P570": [
                make_statement("P570", "time", "+1980-05-05", references=[gnd_ref]),
                make_statement("P570", "time", "+1980-05-05", references=[snl_ref]),
            ]
        },
    )
    env_same = ScribuntoEnv(store=store_same, page_title="SammeVerdi")
    out_same = env_same.invoke("Modul:Infoboks/motor", "vis", args={"1": "biografi"}, parent_args={})
    assert "Artikler med motstridende opplysninger på Wikidata" not in out_same

    # Preferred rank beats normal rank cleanly without flagging unresolved conflict
    store_pref = WikibaseStore(current_qid="Q779")
    _seed_common_sources(store_pref)
    store_pref.add_entity(
        "Q779",
        labels={"nb": "ForetrukketVerdi"},
        claims={
            "P569": [
                make_statement("P569", "time", "+1900-01-02", rank="normal", references=[nbl_ref]),
                make_statement("P569", "time", "+1900-01-01", rank="preferred", references=[gnd_ref]),
            ]
        },
    )
    env_pref = ScribuntoEnv(store=store_pref, page_title="ForetrukketVerdi")
    out_pref = env_pref.invoke("Modul:Infoboks/motor", "vis", args={"1": "biografi"}, parent_args={})
    assert "1. januar 1900" in out_pref
    assert "Artikler med motstridende opplysninger på Wikidata" not in out_pref

    # utvalg konflikt modes: beste_kilde vs vis_alle vs skjul
    env_u = ScribuntoEnv(store=store, page_title="Konfliktperson")
    utvalg = env_u.lua.globals().require("Modul:WikidataKjerne/utvalg")
    kjerne = env_u.lua.globals().require("Modul:WikidataKjerne")

    konf_stmts = env_u.to_lua(
        [
            make_statement("P19", "wikibase-item", "Q10", references=[gnd_ref]),
            make_statement("P19", "wikibase-item", "Q20", references=[snl_ref]),
        ]
    )
    gr_best = utvalg.utvalg("Q777", env_u.to_lua({"property": "P19", "velg": "beste", "konflikt": "beste_kilde"}), konf_stmts)
    assert len(gr_best[1].utsagn) == 1
    assert gr_best[1].utsagn[1].mainsnak.datavalue.value.id == "Q20"

    gr_all = utvalg.utvalg("Q777", env_u.to_lua({"property": "P19", "velg": "beste", "konflikt": "vis_alle"}), konf_stmts)
    assert len(gr_all[1].utsagn) == 2

    sp_skjul = env_u.to_lua({})
    gr_hide = utvalg.utvalg("Q777", env_u.to_lua({"property": "P19", "velg": "beste", "konflikt": "skjul", "sporing": sp_skjul}), konf_stmts)
    assert len(from_lua(gr_hide)) == 0
    assert sp_skjul.motstridendeWikidata is True

    # hentBefolkning picks SSB (score=1) over competing blog (score=45) on identical date
    bef = kjerne.hentBefolkning(env_u.to_lua({"qid": "Q777", "krevKilde": True, "sporing": env_u.to_lua({})}))
    assert bef.belop == "1234"
    assert bef.harKonflikt is True
