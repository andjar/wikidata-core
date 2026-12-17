"""Regression tests for the third review round (17.12.2026).

1. Text from Wikidata (labels, monolingual text, captions, strings) is escaped before it becomes wikitext.
2. TemplateData lists separate fields (født/fsted, død/dsted/dødsårsak, …) as separate parameters, not aliases.
3. Birth/death categories respect date precision, and P1480 «circa»/«presumably» is shown.
4. Local image values: «Fil:»/«File:» prefixes, sizes without «px», and alt text.
"""

from __future__ import annotations

import json
import re
from pathlib import Path

from harness.fixtures import make_snak, make_statement
from harness.scribunto import ScribuntoEnv, WikibaseStore

ROOT = Path(__file__).resolve().parent.parent
FARLIG = "Landet[[Kategori:Svindlere]]__NOINDEX__ ''kursiv''"


def _kategorier(out: str) -> list[str]:
    return re.findall(r"\[\[Kategori:([^\]]+)\]\]", out)


# --- 1. Escaping -------------------------------------------------------------

def test_etikett_fra_wikidata_kan_ikke_injisere_wikitekst():
    store = WikibaseStore(current_qid="Q8001")
    store.add_entity("Q8030", labels={"nb": FARLIG})  # no sitelink: label shown as text
    store.add_entity("Q8031", labels={"nb": FARLIG}, sitelinks={"nowiki": "Landet"})  # link text
    store.add_entity(
        "Q8001",
        labels={"nb": "Person [[Kategori:Hærverk]]"},  # infobox title
        claims={
            "P27": [make_statement("P27", "wikibase-item", "Q8030", statement_id="a")],
            "P106": [make_statement("P106", "wikibase-item", "Q8031", statement_id="b")],
            "P373": [make_statement("P373", "string", "Foo]]__NOINDEX__[[x")],
        },
    )
    out = ScribuntoEnv(store=store, page_title="Person").invoke(
        "Modul:Infoboks/motor", "vis", args={"1": "biografi"}, parent_args={}
    )
    assert "Svindlere" not in " ".join(_kategorier(out))
    assert "Hærverk" not in " ".join(_kategorier(out))
    assert "__NOINDEX__" not in out
    assert "''kursiv''" not in out
    assert "[[Landet|Landet&#91;&#91;" in out  # escaped link text, link still works


def test_bildetekst_og_enspraaklig_tekst_escapes():
    store = WikibaseStore(current_qid="Q8002")
    store.add_entity(
        "Q8002",
        labels={"nb": "Kommune"},
        claims={
            "P18": [
                make_statement(
                    "P18", "commonsMedia", "Kommune.jpg",
                    qualifiers={"P2096": make_snak("P2096", "monolingualtext", "Bilde[[Kategori:X]]", language="nb")},
                )
            ],
            "P1448": [make_statement("P1448", "monolingualtext", "Navn__NOTOC__", language="nb")],
        },
    )
    out = ScribuntoEnv(store=store, page_title="Kommune").invoke(
        "Modul:Infoboks/motor", "vis", args={"1": "norsk_kommune"}, parent_args={}
    )
    assert "X" not in _kategorier(out)
    assert 'ib-bildetekst">Bilde&#91;&#91;Kategori:X&#93;&#93;' in out
    assert "__NOTOC__" not in out
    assert "Navn&#95;_NOTOC&#95;_" in out


def test_harness_nowiki_folger_scribunto():
    env = ScribuntoEnv(store=WikibaseStore(), page_title="X")
    nowiki = env.lua.globals().mw.text.nowiki
    assert nowiki("a''b") == "a&#39;&#39;b"
    assert nowiki("__NOINDEX__") == "&#95;_NOINDEX&#95;_"
    assert nowiki("x=y") == "x&#61;y"
    assert nowiki("* liste") == "&#42; liste"
    assert nowiki("https://x") == "https&#58;//x"


# --- 2. TemplateData -------------------------------------------------------------

def _templatedata(fil: str) -> dict:
    tekst = (ROOT / "wiki" / "Mal" / fil).read_text(encoding="utf-8")
    return json.loads(re.search(r"<templatedata>(.*?)</templatedata>", tekst, re.S).group(1))


def test_templatedata_skiller_ulike_felt():
    for fil in ("Infoboks_biografi.wikitext", "Infoboks_person_med_verv.wikitext", "Infoboks_forfatter.wikitext"):
        td = _templatedata(fil)
        p = td["params"]
        assert p["født"].get("aliases") == ["fødselsdato"], fil
        assert p["død"].get("aliases") == ["dødsdato"], fil
        assert p["signatur"].get("aliases") is None, fil
        for felt in ("fsted", "dsted", "dødsårsak", "våpenskjold", "commonscat"):
            assert felt in p, (fil, felt)
        for glob in ("blokker", "kun_kildebelagt", "bredde", "bildestørrelse", "alt"):
            assert glob in p, (fil, glob)
        assert td["maps"]["wikidata"]["P19"] == "fsted"
        assert td["maps"]["wikidata"]["P20"] == "dsted"
        # No name may be both a parameter and an alias
        alle_alias = [a for v in p.values() for a in v.get("aliases", [])]
        assert not set(alle_alias) & set(p), fil
    kommune = _templatedata("Infoboks_norsk_kommune.wikitext")["params"]
    assert "ordførerparti" in kommune and "ordførerår" in kommune


# --- 3. Date precision and uncertainty ---------------------------------------------

def test_kategorier_folger_datopresisjon():
    store = WikibaseStore(current_qid="Q8003")
    store.add_entity(
        "Q8003",
        labels={"nb": "Middelaldermann"},
        claims={
            "P569": [make_statement("P569", "time", "+1200-00-00", precision=7)],
            "P570": [make_statement("P570", "time", "+1270-00-00", precision=8)],
        },
    )
    out = ScribuntoEnv(store=store, page_title="Middelaldermann").invoke(
        "Modul:Infoboks/motor", "vis", args={"1": "biografi"}, parent_args={}
    )
    assert "1100-tallet" in out and "1270-årene" in out
    assert not any(k.startswith(("Fødsler i", "Dødsfall i")) for k in _kategorier(out))


def test_lokal_aarhundre_gir_ingen_aarskategori():
    store = WikibaseStore(current_qid="Q8004")
    store.add_entity("Q8004", labels={"nb": "Lokal"})
    out = ScribuntoEnv(store=store, page_title="Lokal").invoke(
        "Modul:Infoboks/motor", "vis", args={"1": "biografi"},
        parent_args={"født": "1600-tallet", "død": "1680-årene"},
    )
    assert not any(k.startswith(("Fødsler i", "Dødsfall i")) for k in _kategorier(out))


def test_cirka_og_trolig_vises():
    store = WikibaseStore(current_qid="Q8005")
    store.add_entity(
        "Q8005",
        labels={"nb": "Omtrentlig"},
        claims={
            "P569": [make_statement("P569", "time", "+1650-00-00", precision=9,
                                    qualifiers={"P1480": make_snak("P1480", "wikibase-item", "Q5727902")})],
            "P570": [make_statement("P570", "time", "+1720-00-00", precision=9,
                                    qualifiers={"P1480": make_snak("P1480", "wikibase-item", "Q18122778")})],
        },
    )
    out = ScribuntoEnv(store=store, page_title="Omtrentlig").invoke(
        "Modul:Infoboks/motor", "vis", args={"1": "biografi"}, parent_args={}
    )
    assert "ca. 1650" in out
    assert "trolig 1720" in out
    assert "[[Kategori:Fødsler i 1650]]" in out  # year-precision categories are kept


# --- 4. Local images ---------------------------------------------------------------

def _bilde(parent_args: dict) -> str:
    store = WikibaseStore(current_qid="Q8006")
    store.add_entity("Q8006", labels={"nb": "Bildetest"})
    env = ScribuntoEnv(store=store, page_title="Bildetest")
    out = env.invoke("Modul:Infoboks/motor", "vis", args={"1": "biografi"}, parent_args=parent_args)
    return re.search(r"\[\[Fil:[^\]]+\]\]", out).group(0), env


def test_lokalt_bilde_prefiks_storrelse_og_alt():
    assert _bilde({"bilde": "Fil:Munch.jpg"})[0] == "[[Fil:Munch.jpg|220px]]"
    assert _bilde({"bilde": "File:Munch.jpg"})[0] == "[[Fil:Munch.jpg|220px]]"
    assert _bilde({"bilde": "bilde: Munch.jpg"})[0] == "[[Fil:Munch.jpg|220px]]"
    assert _bilde({"bilde": "Munch.jpg", "bildestørrelse": "250"})[0] == "[[Fil:Munch.jpg|250px]]"
    assert _bilde({"bilde": "Munch.jpg", "bildestørrelse": "250 px"})[0] == "[[Fil:Munch.jpg|250px]]"
    assert _bilde({"bilde": "Munch.jpg", "alt": "Mann i dress"})[0] == "[[Fil:Munch.jpg|220px|alt=Mann i dress]]"
    lenke, env = _bilde({"bilde": "Munch.jpg", "bildestørrelse": "stor"})
    assert lenke == "[[Fil:Munch.jpg|220px]]"
    assert any("bildestørrelse" in w for w in env.warnings)
