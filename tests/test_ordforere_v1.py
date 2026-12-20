"""The mayor list reads one shared Wikidataindeks v1 page and gives the same table as the old data page."""
from __future__ import annotations

import pytest

from harness.fixtures import make_statement
from harness.indeks import relation
from harness.scribunto import ScribuntoEnv
from harness.wikidata_utdrag import load_utdrag
from test_tabell_ordforere import DATA, DATASIDE, KOMMUNER, LIVE, ROOT

KLASSE = "Q87008012"
FELLES = f"Mal:Wikidataindeks/v1/P39/klasse/{KLASSE}"
V1 = "\n".join(relation(r["posisjoner"], "P39", r["ordforere"]) for r in LIVE["rader"])
VERV = {r["kid"]: r["posisjoner"] for r in LIVE["rader"]}


def store(p1313=True):
    s = load_utdrag(DATA / "ordforere.json")
    for kid, verv in VERV.items():
        if p1313:
            s.entities[kid]["claims"]["P1313"] = [make_statement("P1313", "wikibase-item", verv)]
        s.entities.setdefault(verv, {"id": verv, "labels": {}, "claims": {}, "sitelinks": {}})
        s.entities[verv]["claims"]["P31"] = [make_statement("P31", "wikibase-item", KLASSE)]
    return s


def kjor(kid, pages, s=None, **args):
    env = ScribuntoEnv(store=s or store(), wiki_dir=ROOT / "wiki", page_title="Test", pages=pages)
    out = env.invoke("Modul:Tabell/motor", "vis", args={"1": "ordførere"}, parent_args={"kommune": kid, **args})
    return out, env


@pytest.mark.parametrize("kid", KOMMUNER)
def test_felles_side_gir_samme_tabell_som_den_gamle(kid):
    gammel, _ = kjor(kid, {"Mal:Ordførerliste/data": DATASIDE})
    ny, env = kjor(kid, {"Mal:Ordførerliste/data": DATASIDE, FELLES: V1})
    assert 'class="error"' not in ny and ny == gammel and env.warnings == []


@pytest.mark.parametrize("kid", KOMMUNER)
def test_data_parameter_kan_peke_paa_felles_side(kid):
    gammel, _ = kjor(kid, {"Mal:Ordførerliste/data": DATASIDE})
    ny, _ = kjor(kid, {"Mal:Ordførere": V1}, data="Mal:Ordførere")
    assert ny == gammel


def test_felles_side_kan_deles_i_flere():
    gammel, _ = kjor("Q499575", {"Mal:Ordførerliste/data": DATASIDE})
    rader = V1.split("\n}}\n")
    a, b = rader[0] + "\n}}", "\n}}\n".join(rader[1:])
    ny, _ = kjor("Q499575", {"Mal:A": a, "Mal:B": b}, data="Mal:A, Mal:B")
    assert ny == gammel


def test_uten_felles_side_brukes_den_gamle():
    out, _ = kjor("Q112855", {"Mal:Ordførerliste/data": DATASIDE})
    assert 'class="error"' not in out and "Siv Aglen" in out


def test_kommune_uten_p1313_gir_feilmelding_og_kategori():
    out, _ = kjor("Q112855", {"Mal:Ordførere": V1}, s=store(p1313=False), data="Mal:Ordførere")
    assert out.startswith('<span class="error">Ordførerliste: kommunen mangler ordførerverv (P1313)')
    assert out.endswith("[[Kategori:Ordførerlister med mangler i Wikidata]]")


def test_verv_som_mangler_paa_felles_side_gir_feilmelding():
    uten = relation(VERV["Q56869"], "P39", "Q1")
    out, _ = kjor("Q112855", {FELLES: uten})
    assert 'class="error"' in out and "mangler ønsket gruppe" in out
