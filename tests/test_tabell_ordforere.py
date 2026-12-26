"""Modul:Tabell/ordførere (definition + Modul:Tabell/format/embete) against Modul:Ordførerliste.

Real data from 17.12.2026 for Haram (Q499575), Brønnøy (Q112855) and Asker (Q56869):
  tests/data/ordforere.json       Wikidata snapshot (tools/hent_wikidata_utdrag.js)
  tests/data/ordforere_live.json  the rows from Mal:Ordførerliste/data and the live output of
                                  {{#invoke:Ordførerliste|liste|kommune=…}} on no.wikipedia.org
  tests/originaler/Modul/Ordforerliste.lua  byte-identical copy of the live module

The original module in the harness reproduces the live output exactly, so the snapshot is complete. The new
table matches it except for two deliberate fixes, checked separately.
"""

from __future__ import annotations

import json
import re
from pathlib import Path

import pytest

from harness.fixtures import make_snak, make_statement
from harness.scribunto import ScribuntoEnv, WikibaseStore
from harness.wikidata_utdrag import load_utdrag

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "tests" / "data"
LIVE = json.loads((DATA / "ordforere_live.json").read_text(encoding="utf-8"))
DATASIDE = "\n".join(
    "{{/radmal\n| kid=%s\n| posisjoner=%s\n| ordforere=%s\n}}" % (r["kid"], r["posisjoner"], r["ordforere"])
    for r in LIVE["rader"]
)


def _kjor(kid, ny=True, store=None, **args):
    store = store or load_utdrag(DATA / "ordforere.json")
    env = ScribuntoEnv(store=store, wiki_dir=ROOT / ("wiki" if ny else "tests/originaler"), page_title="Test",
                       pages={"Mal:Ordførerliste/data": DATASIDE})
    if ny:
        out = env.invoke("Modul:Tabell/motor", "vis", args={"1": "ordførere"}, parent_args={"kommune": kid, **args})
    else:
        out = env.invoke("Modul:Ordførerliste", "liste", args={}, parent_args={"kommune": kid, **args})
    return out, env


def _norm(c: str) -> str:
    return re.sub(r"\[\[([^|\]]+)\|\1\]\]", r"[[\1]]", c)


def _celler(html: str):
    """Caption, rows (sitting marker + cell text + party colour) and what follows the table."""
    rader = []
    for attrs, tr in re.findall(r"<tr([^>]*)>(.*?)</tr>", html, re.S):
        rad = ["SITTENDE" if ("rgba(0, 160, 0" in attrs or "wd-rad-sittende" in attrs) else ""]
        for tdattrs, td in re.findall(r"<td([^>]*)>(.*?)</td>", tr, re.S):
            farge = re.search(r"border-left:\s*5px solid (#\w+)", tdattrs)
            rad.append(_norm(td) + ("{" + farge.group(1) + "}" if farge else ""))
        rader.append(rad)
    cap = re.search(r"<caption>(.*?)</caption>", html)
    return (_norm(cap.group(1)) if cap else None), rader, re.sub(r".*</table>", "", html, flags=re.S)


def _norm_rest(s: str) -> str:
    return s.replace('class="wd-tabell-fotnote"', 'style="font-size:85%"').replace('style="font-size:85%;"', 'style="font-size:85%"')


KOMMUNER = ["Q499575", "Q112855", "Q56869"]


@pytest.mark.parametrize("kid", KOMMUNER)
def test_originalen_i_testmiljoet_gir_samme_som_live(kid):
    out, _ = _kjor(kid, ny=False)
    assert out == LIVE["live"][kid]


@pytest.mark.parametrize("kid", KOMMUNER)
def test_ny_tabell_som_live_bortsett_fra_rettelsene(kid):
    out, env = _kjor(kid)
    live_cap, live_rader, live_rest = _celler(LIVE["live"][kid])
    cap, rader, rest = _celler(out)
    assert cap == live_cap
    assert len(rader) == len(live_rader)
    avvik = [(i, a, b) for i, (a, b) in enumerate(zip(live_rader, rader)) if a != b]
    if kid == "Q499575":
        # Sjur Olsen Hatlemark (d. 1859) kan ikke ha sittet til 1922: sluttåret antas ut fra dødsåret
        assert [(i, a[2], b[2]) for i, a, b in avvik] == [(0,
            '1837–<span style="border-bottom:1px dotted" title="Sluttår mangler i Wikidata; antatt ut fra neste periode">1922</span>',
            '1837–<span class="wd-antatt" title="Sluttår mangler i Wikidata; antatt ut fra dødsåret">1859</span>')]
        assert _norm_rest(rest) == _norm_rest(live_rest.replace("ut fra neste periode.", "ut fra dødsåret."))
    elif kid == "Q56869":
        # Asker (bygd) ble avviklet i 2019: Lene Conradi er ikke sittende ordfører i den kommunen
        (i, a, b), = avvik
        assert a[0] == "SITTENDE" and b[0] == "" and a[2] == "2007–"
        assert b[2].startswith("2007–<span") and "kommunen ble avviklet" in b[2] and b[2].endswith(">2019</span>")
        assert a[1:2] + a[3:] == b[1:2] + b[3:]
    else:
        assert avvik == [] and _norm_rest(rest) == _norm_rest(live_rest)
    assert env.warnings == []
    assert not any(a == "X" for _, a in env.store.entity_usage)


def test_ukjent_dodsdato_er_ikke_sittende():
    store = load_utdrag(DATA / "ordforere.json")
    # Siv Aglen (sittende i Brønnøy) får «ukjent verdi» som dødsdato
    store.entities["Q123146504"]["claims"]["P570"] = [make_statement("P570", "time", None, snaktype="somevalue")]
    out, _ = _kjor("Q112855", store=store)
    orig, _ = _kjor("Q112855", ny=False, store=store)
    assert "rgba(0, 160, 0" in orig                       # Modul:Ordførerliste viste henne som sittende
    assert "wd-rad-sittende" not in out
    assert "2023–?" in out


def test_rediger_og_tittel_kan_slaas_av():
    out, _ = _kjor("Q112855", rediger="nei", tittel="nei")
    assert "✎" not in out and "<caption>" not in out
    assert "Kilde: [[d:Q112855|Wikidata]].</div>" in out


def test_kommune_uten_data_gir_feilmelding_og_kategori():
    out, _ = _kjor("Q1")
    assert out.startswith('<span class="error">Ordførerliste: ingen data for Q1 – leste [[Mal:Ordførerliste/data]]')
    assert out.endswith("[[Kategori:Ordførerlister med mangler i Wikidata]]")


def test_kolonner_fra_radens_element_og_skjult_bildekolonne():
    # Ingen av Haram-ordførerne unntatt Otterlei har bilde; uten ham forsvinner bildekolonnen helt
    store = load_utdrag(DATA / "ordforere.json")
    store.entities["Q12716166"]["claims"]["P18"] = []
    out, _ = _kjor("Q499575", store=store)
    _, rader, _ = _celler(out)
    assert all(len(r) in (2, 4) for r in rader)             # merknadsrad: 1 celle, vanlig rad: 3 celler
    assert 'colspan="3"' in out and "[[Fil:" not in out
