"""Exercise the row contract between Listeria and the actual article entry points."""
import json
from pathlib import Path

import pytest

from harness.indeks import captured_day, relation, row
from harness.scribunto import ScribuntoEnv, WikibaseStore
from harness.wikidata_utdrag import load_utdrag
from tools.bundle import pages

DATA = Path(__file__).parent / "data"
DAY = "2021-12-01"
TEAM = dict(type="relasjon", gruppe="Q18656", egenskap="P54", tidsregel="på_dato",
            dato=DAY, antall=1, liste="Q11571@P54")
EVENT = dict(type="hendelser", gruppe="Q5", dato=DAY, antall=2,
             liste="Q2@P39:P580 Q2@P39:P582")


def team(text, **extra):
    env = ScribuntoEnv(store=load_utdrag(DATA / "lagperioder.json"), pages={"A": text, **extra})
    result = env.invoke("Modul:WikidataOppskrift", "tabell",
                        args=dict(grunnlag="samling", relasjon="P54", tidsregel="på_dato",
                                  kolonne1="navn", kolonne2="fra", kolonne3="kilder"),
                        parent_args=dict(qid="Q18656", data=",".join(["A", *extra]), dato=DAY))
    return result, env


def date_page(day, text, **kwargs):
    env = ScribuntoEnv(store=WikibaseStore(entities=json.loads((DATA / "dates.json").read_text())),
                       pages={"Mal:Wikidataindeks/v1/dato/A": text})
    out = env.invoke("Modul:Datoside", "side", parent_args=dict(dato=day, data="A", **kwargs))
    return out, env


@pytest.mark.parametrize("path", sorted((DATA / "datoside").glob("*.wikitext")))
def test_captured_days_keep_text_and_references(path):
    rows = captured_day(path)
    before, old = date_page(path.stem, rows)
    # Repeating a candidate in another part must not duplicate facts or references.
    env = ScribuntoEnv(store=WikibaseStore(entities=json.loads((DATA / "dates.json").read_text())),
                       pages={"Mal:A": rows, "Mal:B": rows})
    after = env.invoke("Modul:Datoside", "side", parent_args=dict(dato=path.stem, data="Mal:A,Mal:B"))
    assert 'class="error"' not in after and before == after
    assert old.strip_markers == env.strip_markers
    assert old.store.accessed_entities == env.store.accessed_entities


def test_each_refresh_checks_its_own_key_count():
    # The same group may gain or lose a key without changing the number of people.
    for count, keys in [(1, "Q2@P39:P580"), (2, EVENT["liste"]), (0, None)]:
        env = ScribuntoEnv(pages={"A": row(EVENT, antall=count, liste=keys)})
        reader = env.lua.globals().require("Modul:WikidataKjerne/dataside")
        data = reader.hent("A")
        assert len(data.orden) == (1 if count else 0)
        if count:
            assert len(data.elementer.Q2.kandidater) == count


def test_missing_key_for_the_same_person_is_detected():
    out, _ = date_page(DAY, row(EVENT, liste="Q2@P39:P580"), hendelser="Manuell tekst")
    assert "antall nøkler" in out and "Manuell tekst" in out and "Wikidataindekser med feil" in out


@pytest.mark.parametrize("fields", [
    dict(antall=None), dict(antall=0), dict(antall=2), dict(antall="1.0"), dict(nokler=1),
    dict(liste=None), dict(liste="Q11571"), dict(liste="Q11571@P39"),
    dict(liste="Q11571@P54:P580"), dict(liste="Q11571@P54 Q11571@P54", antall=2),
    dict(egenskap="P39", liste="Q11571@P39"), dict(egenskap=None),
    dict(type="hendelser"), dict(type=None), dict(ukjent="test"), dict(tidsregel=None),
    dict(tidsregel="hendelse_på"), dict(dato="2021-02-29"), dict(dato="2021-12-02"),
    dict(til="2021-12-01"), dict(gyldig_til="0000-01-01"),
    dict(tidsregel="overlapper", dato=None, fra="2021-01-01", til="2021-12-31"),
])
def test_bad_part_stops_before_looking_up_candidates(fields):
    out, env = team(row(TEAM), B=row(TEAM, **fields))
    assert 'class="error"' in out and "Wikidataindekser med feil" in out and "B" in out
    assert "Q11571" not in env.store.accessed_entities and not env.strip_markers


def test_a_split_index_needs_the_group_on_one_part_only():
    # Store indekser kan deles, for eksempel etter fylke. Gruppen står da bare på én av sidene.
    out, env = team(row(TEAM), B=row(TEAM, gruppe="Q1"))
    assert 'class="error"' not in out and "Cristiano Ronaldo" in out
    out, env = team(row(TEAM, gruppe="Q2"), B=row(TEAM, gruppe="Q1"))
    assert "mangler ønsket gruppe på A, B" in out and "Q11571" not in env.store.accessed_entities


@pytest.mark.parametrize("broken", [
    row(TEAM), row(TEAM, gruppe="Q1", dato="2020-02-29"), row(TEAM).replace("/v1", "/v2"),
    "{{Wikidataindeks/v1|gruppe=Q1", "{{Wikidataindeks/v1|liste={{mal}}}}",
    "{{Wikidataindeks/rad|gruppe=Q1|antall=0}}", "{{Datoside/radmal|kid=Q5|antall=0}}",
])
def test_no_mixed_incomplete_or_duplicate_groups(broken):
    out, _ = team(row(TEAM) + broken)
    assert 'class="error"' in out and "Cristiano" not in out


def test_stale_warning_and_group_deduplication():
    out, env = team(row(TEAM), B=row(TEAM, gyldig_til="2010-01-01"))
    assert "Utdaterte Wikidataindekser" in out and out.count("Cristiano Ronaldo") == 1
    assert "27. august 2021" in out and "2003" not in out
    assert any("utdatert dataside B" in w for w in env.warnings)
    assert sum(tag == "ref" for tag, _, _ in env.strip_markers.values()) == 1


def test_verified_empty_and_missing_are_different_for_both_types():
    assert team(row(TEAM, antall=0, liste=None))[0] == "Ingen treff."
    empty = row(EVENT, gruppe="Q35120", antall=0, liste=None)
    assert 'class="error"' not in date_page(DAY, empty)[0]
    for invalid in ["", "{{Wikidataindeks/rad|gruppe=Q18656}}", row(TEAM, antall=None, liste=None),
                    row(TEAM, antall=1, liste=None)]:
        assert 'class="error"' in team(invalid)[0]
    for invalid in [row(EVENT, dato="2020-01-01"), row(TEAM), row(EVENT, egenskap="P39")]:
        assert "Wikidataindekser med feil" in date_page(DAY, invalid)[0]


def test_period_must_match_the_requested_rule_and_dates():
    period = dict(type="relasjon", gruppe="Q2334076", egenskap="P39", tidsregel="overlapper",
                  antall=1, liste="Q57665@P39", fra="2000-01-01", til="2014-01-01")
    env = ScribuntoEnv(store=load_utdrag(DATA / "oslo_stoltenberg.json"),
                       pages={"A": row(period), "B": row(period, tidsregel=None, fra=None, til=None)})

    def render(page="A", rule="overlapper", end="2014-01-01"):
        return env.invoke("Modul:WikidataOppskrift", "forHver",
                          args=dict(grunnlag="samling", relasjon="P39", tidsregel=rule, kolonne1="navn"),
                          parent_args=dict(qid="Q2334076", data=page, fra="2000-01-01", til=end))

    assert render().count("Stoltenberg") == 2
    assert "feil tidsregel" in render(rule="i_periode")
    assert "feil tidsrom" in render(end="2005-01-01")
    assert render("B", end="2005-01-01").count("Stoltenberg") == 1


def test_bibliography_shares_index_between_views():
    data = row(dict(type="relasjon", gruppe="Q36661", egenskap="P50", antall=1,
                    liste="Q669694@P50"))
    store = WikibaseStore(entities=json.loads((DATA / "collections.json").read_text()))
    env = ScribuntoEnv(store=store, pages={"A": data})
    for method in ("tabell", "forHver"):
        out = env.invoke("Modul:WikidataOppskrift", method, args={"grunnlag": "bibliografi"},
                         parent_args=dict(qid="Q36661", data="A"))
        assert "Et dukkehjem" in out and "1879" in out


def test_bundle_has_all_index_pages():
    files = {title: text for title, _, text in pages()}
    base = "Mal:Wikidataindeks/v1"
    assert base in files and "VALUES ?cal { wd:Q1985727 wd:Q1985786 }" in files[base + "/dato/spørring"]
    pairs = [
        ("dato/<YYYY-MM-DD>", "dato/spørring"),
        ("merkedager", "merkedager/spørring"),
        ("P54/<QID>", "P54/spørring"),
        ("<PID>/klasse/<QID>", "klasse/spørring"),
        ("P39/klasse/<QID>", "P39/klasse/spørring"),
        ("P50/<QID>", "P50/spørring"),
        ("P131/<QID>", "P131/spørring"),
        ("P629/<QID>", "P629/spørring"),
    ]
    for path, query_path in pairs:
        text = files[base + "/" + path]
        query = files[base + "/" + query_path]
        assert f"|sparql={{{{Wikidataindeks/v1/{query_path}" in text
        assert "|row_template=Wikidataindeks/v1" in text
        assert "?antall:antall,?liste:liste" in text
        assert query.count("COUNT(") == 1 and "(COUNT(DISTINCT ?par) AS ?antall)" in query
        assert "GROUP_CONCAT(DISTINCT COALESCE(?par," in query
        assert "nokler" not in text + query + files[base]
        assert "|skip_table=true" in text
    for category in ["Datosider", "Wikidataindekser med feil", "Utdaterte Wikidataindekser"]:
        assert "__HIDDENCAT__" in files["Kategori:" + category]


def test_metadata_includes_every_part_and_retains_group_membership():
    env = ScribuntoEnv(pages={
        "A": row(EVENT) + row(EVENT, gruppe="Q3", antall=1, liste="Q2@P39:P580"),
        "B": row(EVENT, antall=0, liste=None, gyldig_til="2001-01-01"),
    })
    reader = env.lua.globals().require("Modul:WikidataKjerne/dataside")
    data = reader.hent(env.to_lua(["A", "B"]), env.to_lua(dict(type="hendelser", dato=DAY)))
    assert data.utdatert and list(data.orden.values()) == ["Q2"]
    first, last = data.sider.values()
    assert first.dato == DAY and first.type == "hendelser" and not first.tom and not first.utdatert
    assert last.tom and last.utdatert and last.side == "B"
    assert set(data.elementer.Q2.grupper.Q3) == {"P39:P580"}
    assert set(data.elementer.Q2.grupper.Q5) == {"P39:P580", "P39:P582"}
    assert "annen dato" in reader.hent("A", env.to_lua(dict(dato="2024-02-29")))[1]


def test_statement_exclusion_precedes_one_row_per_item():
    store = load_utdrag(DATA / "oslo_stoltenberg.json")
    env = ScribuntoEnv(store=store)
    ids = [s["id"] for s in store.entities["Q57665"]["claims"]["P39"]
           if s["mainsnak"].get("datavalue", {}).get("value", {}).get("id") == "Q2334076"]
    assert len(ids) == 2

    def render(skip):
        return env.invoke("Modul:WikidataOppskrift", "forHver", args=dict(
            grunnlag="samling", relasjon="P39", tidsregel="overlapper", rad="element",
            kolonne1="navn", kolonne2="fra"), parent_args=dict(
            qid="Q2334076", elementer="Q57665", fra="2000-01-01", til="2014-01-01", utelat_hendelse=skip))

    assert render("") == render("Q57665@P39") == "Ingen treff."
    results = [render(i) for i in ids]
    assert all(r.count("Stoltenberg") == 1 for r in results)
    assert sorted("2005" in r for r in results) == [False, True]


def test_dense_pages_share_one_budget_per_article():
    from tools.benchmark import dense_date_case

    day = "2021-10-14"
    _, entities, _, _, _, _, _ = dense_date_case(600)

    def render(parts):
        pages = {f"Mal:Del{i}": row(EVENT, dato=day, antall=len(ids),
                                   liste=" ".join(k + "@P569" for k in ids))
                 for i, ids in enumerate(parts)}
        env = ScribuntoEnv(store=WikibaseStore(entities=entities), pages=pages)
        out = env.invoke("Modul:Datoside", "side", parent_args={"dato": day, "data": ",".join(pages)})
        count = sum(map(len, parts))
        assert out.count("Testperson ") == count
        assert sum(tag == "ref" for tag, _, _ in env.strip_markers.values()) == count

    ids = list(entities)
    for size in (194, 450):
        render([ids[:size]])
    halves = [ids[:300], ids[300:]]
    with pytest.raises(RuntimeError, match="Wikibase entity access limit exceeded"):
        render(halves)
    for part in halves:
        render([part])


@pytest.mark.parametrize("name,group,path,scope", [
    ("Lagspillere", "Q18656", "P54/Q18656", dict(dato=DAY)),
    ("Innehavere_av_verv", "Q2334076", "P39/Q2334076",
     dict(fra="2000-01-01", til="2014-01-01")),
    ("Bibliografi", "Q36661", "P50/Q36661", {}),
    ("Verk_i_punktliste", "Q36661", "P50/Q36661", {}),
    ("Utgivelser_etter_aar", "Q669694", "P629/Q669694", {}),
    ("Bygninger_i_kommune", "Q5245991", "P131/Q5245991", {}),
])
def test_default_pages_match_the_shipped_queries(name, group, path, scope):
    from tools.recipes import recipes

    method, args = next((m, a) for p, _, m, a in recipes() if p.stem == name)
    title = "Mal:Wikidataindeks/v1/" + path
    data = relation(group, path.split("/")[0], "")
    env = ScribuntoEnv(pages={title: data})
    out = env.invoke("Modul:WikidataOppskrift", method, args=args, parent_args=dict(qid=group, **scope))
    assert out == "Ingen treff." and not env.warnings
    assert "utelat_hendelse" in env.invoke("Modul:WikidataOppskrift", method,
                                          args=dict(args, visning="templatedata"))


def test_unbounded_generic_relationship_does_not_guess_a_restrictive_query():
    env = ScribuntoEnv(pages={"Mal:Wikidataindeks/v1/P50/Q1": relation("Q1", "P50", "")})
    out = env.invoke("Modul:WikidataOppskrift", "tabell", args=dict(grunnlag="samling", relasjon="P50"),
                     parent_args={"qid": "Q1"})
    assert "Oppgi elementer" in out and "Wikidataindekser med feil" not in out


@pytest.mark.parametrize("recipe,group,pid,items", [
    ("bygninger", "Q5245991", "P131", "Q43280"),
    ("utgivelser", "Q669694", "P629", "Q50249887 Q59994201"),
])
def test_manual_and_indexed_presets_keep_the_same_content(recipe, group, pid, items):
    title = f"Mal:Wikidataindeks/v1/{pid}/{group}"

    def render(**params):
        store = WikibaseStore(entities=json.loads((DATA / "collections.json").read_text()))
        env = ScribuntoEnv(store=store, pages={title: relation(group, pid, items)})
        text = env.invoke("Modul:WikidataOppskrift", "tabell", args=dict(grunnlag=recipe),
                          parent_args=dict(qid=group, **params))
        assert 'class="error"' not in text and text.count("<tr>") == 1 + len(items.split())
        return text, env.strip_markers

    assert render(elementer=items) == render() == render(data=title, elementer=items)
