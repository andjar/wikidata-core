"""Tests for Modul:Infoboks/motor, inheritance, composition, bug fixes, and performance."""

from __future__ import annotations

from harness.fixtures import make_ref, make_snak, make_statement
from harness.scribunto import ScribuntoEnv, WikibaseStore


def test_fixes_all_doc1_bugs_and_parsoid_hoisting():
    store = WikibaseStore(current_qid="Q41406")
    store.add_entity("Q585", labels={"nb": "Oslo"}, sitelinks={"nowiki": "Oslo"})
    store.add_entity("Q221114", labels={"nb": "lungebetennelse"}, sitelinks={"nowiki": "Lungebetennelse"})
    store.add_entity(
        "Q41406",
        labels={"nb": "Edvard Munch"},
        claims={
            "P569": [make_statement("P569", "time", "+1863-12-12")],
            "P570": [make_statement("P570", "time", "+1944-01-23")],
            "P20": [make_statement("P20", "wikibase-item", "Q585")],
            "P509": [make_statement("P509", "wikibase-item", "Q221114")],
        },
    )

    env = ScribuntoEnv(store=store, page_title="Edvard Munch")
    out = env.invoke("Modul:Infoboks/motor", "vis", args={"1": "biografi"}, parent_args={})

    # Bug 1: No "|qv=" inside Dødsfall category sort key
    assert "[[Kategori:Dødsfall 23. januar]]" in out
    assert "|qv=" not in out
    assert "[[Kategori:Dødsfall i 1944]]" in out
    # Bug 3 & 4: P509 dødsårsak rendered cleanly
    assert "[[Lungebetennelse|lungebetennelse]]" in out
    # Bug 6: Zero mw.log debug calls in production
    assert env.logs == []
    # Parsoid: <templatestyles> and [[Kategori:...]] hoisted outside <table>...</table>
    table_start = out.index("<table ")
    table_end = out.index("</table>") + len("</table>")
    table_body = out[table_start:table_end]
    assert "[[Kategori:" not in table_body
    assert "templatestyles" not in table_body
    assert 'class="infobox ib ib-biografi"' in table_body
    assert "infoboks" not in table_body

    # Bug 2: Explicit qid= override for another entity suppresses page birth/death categories
    env2 = ScribuntoEnv(store=store, page_title="Annen artikkel")
    store.current_qid = "Q99999"
    out_qid = env2.invoke("Modul:Infoboks/motor", "vis", args={"1": "biografi"}, parent_args={"qid": "Q41406"})
    assert "[[Kategori:Dødsfall" not in out_qid
    assert "[[Kategori:Fødsler" not in out_qid

    # Direct #invoke with qid= also works even when parent frame has empty args
    out_direct = env2.invoke("Modul:Infoboks/motor", "vis", args={"1": "biografi", "qid": "Q41406"}, parent_args={})
    assert "Edvard Munch" in out_direct
    assert "[[Kategori:Dødsfall" not in out_direct


def test_unknown_params_legacy_slots_and_composition():
    store = WikibaseStore(current_qid="Q36661")
    store.add_entity("Q36661", labels={"nb": "Henrik Ibsen"})

    env = ScribuntoEnv(store=store, page_title="Henrik Ibsen")
    out = env.invoke(
        "Modul:Infoboks/motor",
        "vis",
        args={"1": "biografi"},
        parent_args={
            "blokker": "politiker, forfatter",
            "debut": "Catilina (1850)",
            "verv1": "Stortingsrepresentant",
            "fra1": "1880",
            "til1": "1884",
            "venstre7": "Pseudonym",
            "høyre7": "Brynjolf Bjarme",
            "fødested_typo": "Skien",
        },
    )
    assert "Catilina (1850)" in out
    assert "Stortingsrepresentant" in out
    assert "1880–1884" in out
    assert "Pseudonym" in out
    assert "Brynjolf Bjarme" in out
    assert "Sider med ukjente parametre i Infoboks biografi|fødested_typo" in out
    assert any("fødested_typo" in w for w in env.warnings)


def test_person_med_verv_local_suppresses_wikidata_p39():
    store = WikibaseStore(current_qid="Q57669")
    store.add_entity("Q218998", labels={"nb": "Norges statsminister"}, sitelinks={"nowiki": "Norges statsminister"})
    store.add_entity(
        "Q57669",
        labels={"nb": "Jens Stoltenberg"},
        claims={
            "P31": [make_statement("P31", "wikibase-item", "Q5")],
            "P569": [make_statement("P569", "time", "+1959-03-16")],
            "P39": [make_statement("P39", "wikibase-item", "Q218998")],
        },
    )

    env = ScribuntoEnv(store=store, page_title="Jens Stoltenberg")
    out_lokal = env.invoke(
        "Modul:Infoboks/motor",
        "vis",
        args={"1": "person_med_verv"},
        parent_args={"verv1": "NATOs generalsekretær", "fra1": "2014", "til1": "2024"},
    )
    assert "NATOs generalsekretær" in out_lokal
    assert "Norges statsminister" not in out_lokal

    # Without local vervN, Wikidata P39 renders cleanly; unsourced BLP claim triggers tracking
    env2 = ScribuntoEnv(store=store, page_title="Jens Stoltenberg")
    out_wd = env2.invoke("Modul:Infoboks/motor", "vis", args={"1": "person_med_verv"}, parent_args={})
    assert "Norges statsminister" in out_wd
    assert "Levende personer med ukildebelagte Wikidata-opplysninger i infoboks" in out_wd

    # BLP strict mode hides unsourced claims
    env3 = ScribuntoEnv(store=store, page_title="Jens Stoltenberg")
    out_strict = env3.invoke("Modul:Infoboks/motor", "vis", args={"1": "biografi"}, parent_args={"kun_kildebelagt": "ja"})
    assert "Norges statsminister" not in out_strict


def test_rich_biography_performance_and_usage_budget():
    store = WikibaseStore(current_qid="Q1000")
    store.add_entity("Q746368", labels={"nb": "Store norske leksikon"})
    store.add_entity("Q1563206", labels={"nb": "Norsk biografisk leksikon"})
    store.add_entity("P4342", labels={"nb": "SNL-ID"}, claims={"P1630": [make_statement("P1630", "string", "https://snl.no/$1")], "P9073": [make_statement("P9073", "wikibase-item", "Q746368")]})
    store.add_entity("P5080", labels={"nb": "NBL-ID"}, claims={"P1630": [make_statement("P1630", "string", "https://nbl.snl.no/$1")], "P9073": [make_statement("P9073", "wikibase-item", "Q1563206")]})
    claims = {
        "P31": [make_statement("P31", "wikibase-item", "Q5")],
        "P569": [make_statement("P569", "time", "+1920-01-01", references=[make_ref({"P4342": make_snak("P4342", "external-id", "Test")})])],
        "P570": [make_statement("P570", "time", "+2000-05-05", references=[make_ref({"P5080": make_snak("P5080", "external-id", "Test_NBL")})])],
    }
    for p_idx, pid in enumerate(["P106", "P69", "P166", "P463"], start=1):
        claims[pid] = []
        for i in range(1, 9):
            qid = f"Q{90000 + p_idx * 100 + i}"
            store.add_entity(qid, labels={"nb": f"Element {p_idx}-{i}"}, sitelinks={"nowiki": f"Side {p_idx}-{i}"})
            claims[pid].append(make_statement(pid, "wikibase-item", qid, references=[make_ref({"P4342": make_snak("P4342", "external-id", f"{p_idx}_{i}")})]))
    store.add_entity("Q1000", labels={"nb": "Rik Biografi"}, claims=claims)

    env = ScribuntoEnv(store=store, page_title="Rik Biografi")
    out = env.invoke("Modul:Infoboks/motor", "vis", args={"1": "biografi"}, parent_args={})

    assert "Rik Biografi" in out
    # Stable lookup budget. Measure elapsed time separately across multiple runs.
    assert store.wikibase_calls <= 100
    aspects = {a for _, a in store.entity_usage}
    assert "X" not in aspects
    assert "O" not in aspects


def test_styles_css_dark_mode_inheritance_and_contrast_fallbacks():
    from pathlib import Path
    import re

    css = (Path(__file__).resolve().parent.parent / "wiki" / "Modul" / "Infoboks" / "styles.css").read_text(encoding="utf-8")

    # Child cells must inherit .ib color instead of pinning #202122
    for selector in (".ib-tittel", ".ib-label", ".ib-data"):
        m = re.search(re.escape(selector) + r"\s*\{([^}]*)\}", css)
        assert m is not None
        assert "#202122" not in m.group(1)
        assert not re.search(r"(?<![-\w])color\s*:", m.group(1))

    # Both clientpref-night and clientpref-os override subtle/status text and style Red List SVGs
    for theme in ("html.skin-theme-clientpref-night", "html.skin-theme-clientpref-os"):
        assert f"{theme} .ib-bildetekst" in css
        assert f"{theme} .ib-verv-periode-celle" in css
        assert f"{theme} .ib-rodliste-post img" in css
        assert f"{theme} .wd-alignment--avvik" in css
        assert f"{theme} .wd-alignment--samsvar" in css


def test_declarative_categories_persons_taxa_and_opt_out():
    store = WikibaseStore(current_qid="Q57665")
    # Person institutions/parties/offices + category items
    store.add_entity("Q7002122", sitelinks={"nowiki": "Kategori:Alumni fra Universitetet i Oslo"})
    store.add_entity("Q486156", labels={"nb": "Universitetet i Oslo"}, sitelinks={"nowiki": "Universitetet i Oslo"}, claims={"P3876": [make_statement("P3876", "wikibase-item", "Q7002122")]})
    store.add_entity("Q8579547", sitelinks={"nowiki": "Kategori:Ap-politikere"})
    store.add_entity("Q190219", labels={"nb": "Arbeiderpartiet"}, sitelinks={"nowiki": "Arbeiderpartiet"}, claims={"P6365": [make_statement("P6365", "wikibase-item", "Q8579547")]})
    store.add_entity("Q9064749", sitelinks={"nowiki": "Kategori:Stortingsrepresentanter"})
    store.add_entity("Q9045502", labels={"nb": "stortingsrepresentant"}, sitelinks={"nowiki": "Stortingsrepresentant"}, claims={"P910": [make_statement("P910", "wikibase-item", "Q9064749")]})
    # Category without nowiki sitelink must be skipped safely
    store.add_entity("Q888888", labels={"en": "No nowiki category"}, claims={"P910": [make_statement("P910", "wikibase-item", "Q999111")]})
    store.add_entity("Q999111", labels={"en": "Category:Foreign"})

    store.add_entity(
        "Q57665",
        labels={"nb": "Jens Stoltenberg"},
        claims={
            "P31": [make_statement("P31", "wikibase-item", "Q5")],
            "P569": [make_statement("P569", "time", "+1959-03-16")],
            "P69": [make_statement("P69", "wikibase-item", "Q486156"), make_statement("P69", "wikibase-item", "Q888888")],
            "P102": [make_statement("P102", "wikibase-item", "Q190219")],
            "P39": [make_statement("P39", "wikibase-item", "Q9045502")],
        },
    )

    # 1. Default i18n policy (almaMater/parti/embete = false) makes ZERO extra category lookups
    env_off = ScribuntoEnv(store=store, page_title="Jens Stoltenberg")
    out_off = env_off.invoke("Modul:Infoboks/motor", "vis", args={"1": "biografi"}, parent_args={})
    assert ("Q7002122", "S") not in store.entity_usage
    assert "Alumni fra Universitetet i Oslo" not in out_off
    assert "Ap-politikere" not in out_off
    assert "Stortingsrepresentanter" not in out_off
    assert "[[Kategori:Fødsler i 1959]]" in out_off
    assert "[[Kategori:Levende personer]]" in out_off

    # 2. Enabling policy emits alma mater, party, Stortinget categories cleanly (skipping non-nowiki category)
    env_on = ScribuntoEnv(store=store, page_title="Jens Stoltenberg")
    motor = env_on.lua.globals().require("Modul:Infoboks/motor")
    frame_on = env_on._make_frame(args={"1": "biografi"}, parent_args={})
    out_on = str(
        motor.tegn(
            frame_on,
            "biografi",
            env_on.to_lua({"kategoriPolicy": {"almaMater": True, "parti": True, "embete": True}}),
        )
    )
    assert "[[Kategori:Alumni fra Universitetet i Oslo]]" in out_on
    assert "[[Kategori:Ap-politikere]]" in out_on
    assert "[[Kategori:Stortingsrepresentanter]]" in out_on
    assert "Category:Foreign" not in out_on

    # 3. Per-article |kategorier=nei suppresses all reader-facing infobox categories
    env_no = ScribuntoEnv(store=store, page_title="Jens Stoltenberg")
    motor_no = env_no.lua.globals().require("Modul:Infoboks/motor")
    frame_no = env_no._make_frame(args={"1": "biografi"}, parent_args={"kategorier": "nei"})
    out_no = str(
        motor_no.tegn(
            frame_no,
            "biografi",
            env_no.to_lua({"kategoriPolicy": {"almaMater": True, "parti": True, "embete": True}}),
        )
    )
    assert "[[Kategori:Alumni fra Universitetet i Oslo]]" not in out_no
    assert "[[Kategori:Ap-politikere]]" not in out_no
    assert "[[Kategori:Fødsler i 1959]]" not in out_no
    assert "[[Kategori:Levende personer]]" not in out_no

    # 4. General taxon upward P171 -> P910 walk picks most specific existing nowiki category
    store_tax = WikibaseStore(current_qid="Q82738")
    store_tax.add_entity("Q82738", labels={"nb": "fjellrev"}, claims={"P171": [make_statement("P171", "wikibase-item", "Q185194")]})
    store_tax.add_entity("Q185194", labels={"nb": "ekte rever"}, claims={"P171": [make_statement("P171", "wikibase-item", "Q25324")], "P910": [make_statement("P910", "wikibase-item", "Q15051406")]})
    store_tax.add_entity("Q15051406", labels={"en": "Category:Vulpes"})  # no nowiki sitelink
    store_tax.add_entity("Q25324", labels={"nb": "hundefamilien"}, claims={"P171": [make_statement("P171", "wikibase-item", "Q25306")], "P910": [make_statement("P910", "wikibase-item", "Q70001")]})
    store_tax.add_entity("Q70001", sitelinks={"nowiki": "Kategori:Hundefamilien"})
    store_tax.add_entity("Q25306", labels={"nb": "rovpattedyr"}, claims={"P910": [make_statement("P910", "wikibase-item", "Q70002")]})
    store_tax.add_entity("Q70002", sitelinks={"nowiki": "Kategori:Rovpattedyr"})

    env_tax = ScribuntoEnv(store=store_tax, page_title="Fjellrev")
    kat_mod = env_tax.lua.globals().require("Modul:WikidataKjerne/kategori")
    res_tax = str(kat_mod.takson(env_tax._make_frame(args={"qid": "Q82738"}), env_tax.to_lua({"takson": True})))
    assert res_tax == "[[Kategori:Hundefamilien]]"
    assert "Rovpattedyr" not in res_tax
    assert ("X" not in {a for _, a in store_tax.entity_usage})
