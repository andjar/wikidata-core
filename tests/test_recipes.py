import json
from pathlib import Path

import pytest

from harness.fixtures import make_statement as st, make_snak, make_ref
from harness.indeks import relation
from harness.scribunto import ScribuntoEnv, WikibaseStore, to_lua
from tools.recipes import recipes

DATA = Path(__file__).parent / "data"
REF = make_ref({"P854": make_snak("P854", "url", "https://example.org/source")})


def swimming():
    return WikibaseStore(current_qid="Q117156561", entities=json.loads((DATA / "swimming.json").read_text()))


def run(env, base, mode="tabell", parent=None, **settings):
    return env.invoke("Modul:WikidataOppskrift", mode, args={"grunnlag": base, **settings}, parent_args=parent or {})


def test_generated_pages_and_docs():
    for path, text, mode, args in recipes():
        assert path.read_text() == text
        env = ScribuntoEnv()
        out = env.invoke("Modul:WikidataOppskrift", mode, args={**args, "visning": "dok"})
        assert "wikitable" in out and not env.warnings


def test_custom_fields_local_control_and_no_leak_between_calls():
    store = WikibaseStore(current_qid="Q1")
    store.add_entity("Q1", claims={"P84": [st("P84", "wikibase-item", "Q2")]})
    store.add_entity("Q2", labels={"nb": "Arkitekten"})
    env = ScribuntoEnv(store=store)
    assert "Arkitekten" in run(env, "bygning", "infoboks")
    assert "Arkitekten" not in run(env, "bygning", "infoboks", {"kun_kildebelagt": "ja"})
    assert "Arkitekten" not in run(env, "bygning", "infoboks", {"arkitekt": "uten"})
    out = run(env, "bygning", "infoboks", {"arkitekt": "Lokal", "kun_kildebelagt": "ja"})
    assert "Lokal" in out and "Arkitekten" not in out
    out = run(env, "tom", "infoboks", felt1="P84", etikett1="Tegnet av", format1="lenke")
    assert "Tegnet av" in out and "Arkitekten" in out and not env.warnings
    assert "Tegnet av" not in run(env, "bygning", "infoboks")


@pytest.mark.parametrize("args", [dict(felt1="ukjent"), dict(felt1="P17"), dict(feltt1="land"),
                                  dict(felt1="land", felt2="land"), dict(etikett2="Uten felt"),
                                  dict(felt1="land", format1="lenk"), dict(felt1="land", kilde1="nei")])
def test_actionable_recipe_errors(args):
    env = ScribuntoEnv()
    assert 'class="error"' in run(env, "bygning", "infoboks", **args)
    assert "Oppskrift" in env.warnings[0]


def test_real_swimming_and_synthetic_heat():
    store = swimming()
    store.add_entity("Q1", claims={"P527": [st("P527", "wikibase-item", store.current_qid)]})
    env = ScribuntoEnv(store=store)
    assert "46,40" in run(env, "individuell_tid", kolonne1="utøver", kolonne2="tid")
    assert "3:28,92" in run(env, "stafett", parent={"qid": "Q117156585"})
    assert "Pan Zhanle" in run(env, "heat", parent={"qid": "Q1"})
    assert not env.warnings
    assert "Ukjent" in run(env, "individuell_tid", kolonne1="deltager")


@pytest.mark.parametrize(("base", "pid"), [("bibliografi", "P50"), ("utgivelser", "P629"), ("bygninger", "P131")])
def test_collection_rechecks_targets_types_sources_and_deduplicates(base, pid):
    store = WikibaseStore(current_qid="Q1")
    for i in range(2, 7):
        rel = st(pid, "wikibase-item", "Q1" if i != 4 else "Q7", references=[REF])
        claims = {pid: [rel, rel], "P577": [st("P577", "time", f"+190{i}-01-01")]}
        if i == 5 and pid == "P50":
            claims["P629"] = [st("P629", "wikibase-item", "Q2")]
        if i != 5:
            claims["P31"] = [st("P31", "wikibase-item", "Q41176")]
        store.add_entity(f"Q{i}", labels={"nb": f"Test{i}"}, claims=claims)
    rows = relation("Q1", pid, "Q3 Q2 Q4 Q5") + relation("Q7", pid, "Q6")
    env = ScribuntoEnv(store=store, pages={f"Mal:Wikidataindeks/v1/{pid}/Q1": rows})
    out = run(env, base)
    assert out.count("Test2") == 1 and "Test4" not in out and "Test6" not in out
    assert ("Test5" in out) == (pid == "P629")
    if pid != "P131":
        assert out.index("1902") < out.index("1903")
        assert "1902" not in run(env, base, parent={"kun_kildebelagt": "ja"})
    assert not env.warnings


def test_json_definitions_and_duration_boundary():
    env = ScribuntoEnv(store=swimming())
    assert "46,40" in env.invoke("Modul:Tabell/motor", "vis", args={1: "svomming.json"})
    assert "P84" in env.invoke("Modul:Infoboks/motor", "dok", args={1: "bygning.json"})
    fmt = env.lua.globals().require("Modul:WikidataKjerne/formater")
    sn = to_lua(env.lua, make_snak("P2781", "quantity", "59.999"))
    r = fmt.formaterSnak(sn, "varighet")
    assert r.tekst == "1:00,00" and r.sortering == "59.999"
    assert not env.warnings


def test_attempt_ordinal_and_sourcing():
    store = WikibaseStore(current_qid="Q1")
    store.add_entity("Q1", claims={
        "P710": [st("P710", "wikibase-item", "Q2", references=[REF])],
        "P527": [st("P527", "wikibase-item", "Q3", references=[REF],
                    qualifiers={"P1545": make_snak("P1545", "string", "2")})],
    })
    store.add_entity("Q3", claims={"P710": [st("P710", "wikibase-item", "Q2",
                        qualifiers={"P2043": make_snak("P2043", "quantity", "9.99")})]})
    env = ScribuntoEnv(store=store)
    assert "9,99" in run(env, "teknisk")
    assert "9,99" not in run(env, "teknisk", parent={"kun_kildebelagt": "ja"})


@pytest.mark.parametrize("base,qid,items,expected", [
    ("bygninger", "Q5245991", "Q43280", ["Operahuset i Oslo", "Snøhetta", "2008"]),
    ("bibliografi", "Q36661", "Q669694 Q50249887", ["Et dukkehjem", "1879"]),
    ("utgivelser", "Q669694", "Q50249887 Q59994201", ["1898", "Nora", "1906", "Une maison de poupée"]),
])
def test_real_collections(base, qid, items, expected):
    store = WikibaseStore(current_qid=qid, entities=json.loads((DATA / "collections.json").read_text()))
    rows = relation(qid, {"bygninger": "P131", "bibliografi": "P50", "utgivelser": "P629"}[base], items)
    env = ScribuntoEnv(store=store, pages={"A": rows})
    out = run(env, base, parent={"data": "A"})
    assert all(name in out for name in expected)
    if base == "bibliografi":
        assert "Une maison" not in out
    if base == "utgivelser":
        assert out.index("Nora") < out.index("Une maison")
    assert not env.warnings


def test_registered_column_never_presents_a_partial_population_as_total():
    store = WikibaseStore(current_qid="Q1")
    store.add_entity("Q2", labels={"nb": "Bygget"}, claims={
        "P131": [st("P131", "wikibase-item", "Q1")],
        "P31": [st("P31", "wikibase-item", "Q3")],
        "P1082": [st("P1082", "quantity", 321, references=[REF],
                     qualifiers={"P518": make_snak("P518", "wikibase-item", "Q9")})],
    })
    store.add_entity("Q3", claims={"P279": [st("P279", "wikibase-item", "Q41176")]})
    store.get_referenced_entity_id = lambda *args: None  # direct match unavailable
    env = ScribuntoEnv(store=store, pages={"A": relation("Q1", "P131", "Q2")})
    out = run(env, "bygninger", parent={"data": "A"}, kolonne1="tittel", kolonne2="befolkning")
    assert "Bygget" in out and "321" not in out


def test_primstavdag_infobox_recipe():
    store = WikibaseStore(current_qid="Q2338650")
    # Markusmesse: preferred cake image (no P3831), normal primstav sign (P3831=Q143386377),
    # P31=Q143376818 with P837=April 25 qualifier, top-level P837 has both April 25 and May 8,
    # P361=Slavic folk calendar (should NOT be shown).
    store.add_entity("Q2338650", labels={"nb": "Markusmesse"}, sitelinks={"nowiki": "Markusmesse"}, claims={
        "P31": [
            st("P31", "wikibase-item", "Q1445650"),
            st("P31", "wikibase-item", "Q143376818",
               qualifiers={"P837": make_snak("P837", "wikibase-item", "Q2531")}),
        ],
        "P18": [
            st("P18", "commonsMedia", "San Marko opila.jpg", rank="preferred"),
            st("P18", "commonsMedia", "Primstav-Wille-1786-markusmesse.svg",
               qualifiers={"P3831": make_snak("P3831", "wikibase-item", "Q143386377")}),
        ],
        "P837": [
            st("P837", "wikibase-item", "Q2531"),
            st("P837", "wikibase-item", "Q2555"),
        ],
        "P547": [st("P547", "wikibase-item", "Q31966")],
        "P361": [st("P361", "wikibase-item", "Q18342229")],
    })
    store.add_entity("Q2531", labels={"nb": "25. april"}, sitelinks={"nowiki": "25. april"})
    store.add_entity("Q2555", labels={"nb": "8. mai"}, sitelinks={"nowiki": "8. mai"})
    store.add_entity("Q31966", labels={"nb": "Evangelisten Markus"}, sitelinks={"nowiki": "Evangelisten Markus"})
    store.add_entity("Q18342229", labels={"nb": "Slavic folk calendar"})

    env = ScribuntoEnv(store=store, page_title="Markusmesse")
    out = run(env, "primstavdag", "infoboks")
    # Picks the normal-rank primstav sign despite preferred cake
    assert "Primstav-Wille-1786-markusmesse.svg" in out
    assert "San Marko opila.jpg" not in out
    # Reads P837 qualifier from P31=Q143376818 first, skipping Orthodox May 8
    assert "[[25. april]]" in out
    assert "8. mai" not in out
    assert "[[Evangelisten Markus]]" in out
    assert "Slavic folk calendar" not in out
    assert "[[Kategori:Primstavdager]]" in out
    assert not env.warnings

    # If multiple matching signs exist, preferred matching sign wins
    store.add_entity("Q9001", labels={"nb": "Testdag"}, claims={
        "P31": [st("P31", "wikibase-item", "Q143376818")],
        "P18": [
            st("P18", "commonsMedia", "Sign-normal.svg",
               qualifiers={"P3831": make_snak("P3831", "wikibase-item", "Q143386377")}),
            st("P18", "commonsMedia", "Sign-preferred.svg", rank="preferred",
               qualifiers={"P3831": make_snak("P3831", "wikibase-item", "Q143386377")}),
        ],
        "P837": [st("P837", "wikibase-item", "Q2531")],
    })
    out_pref = run(ScribuntoEnv(store=store, page_title="Testdag"), "primstavdag", "infoboks", {"qid": "Q9001"})
    assert "Sign-preferred.svg" in out_pref and "Sign-normal.svg" not in out_pref
    # Fallback to top-level P837 when P31=Q143376818 has no P837 qualifier
    assert "[[25. april]]" in out_pref

    # If no image has P3831=Q143386377, show no image
    store.add_entity("Q9002", labels={"nb": "UtenTegn"}, claims={
        "P18": [st("P18", "commonsMedia", "Cake-only.jpg", rank="preferred")],
        "P837": [st("P837", "wikibase-item", "Q2531")],
    })
    out_no_img = run(ScribuntoEnv(store=store, page_title="UtenTegn"), "primstavdag", "infoboks", {"qid": "Q9002"})
    assert "Cake-only.jpg" not in out_no_img

    # Local override, suppression with =uten, and kategorier=nei
    out_local = run(env, "primstavdag", "infoboks", {"dato": "25. april (lokalt)", "til_minne_om": "uten", "kategorier": "nei"})
    assert "25. april (lokalt)" in out_local
    assert "Evangelisten Markus" not in out_local
    assert "[[Kategori:Primstavdager]]" not in out_local

    # Non-main namespace (e.g. user sandbox) does not emit content category
    env_user = ScribuntoEnv(store=store, page_title="Bruker:Test/Markusmesse", namespace=2)
    assert "[[Kategori:Primstavdager]]" not in run(env_user, "primstavdag", "infoboks")
