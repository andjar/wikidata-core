"""Declarative tables (Modul:Tabell/motor + definitions) for sports results.

The first group runs the new definitions and the original Modul:SportsResults/* modules side by side on
a real Wikidata snapshot (EM i friidrett 2026, sports/data/em2026_compact.json) and requires identical
cells, except for the differences handled in the parity test, which are deliberate.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "sports"))

from kjor import kjor, miljo, tabellrader  # noqa: E402
from sammenlign import PAR, sammenlign  # noqa: E402

LANG_SPAN = re.compile(r'<span lang="[a-z-]+">(.*?)</span>')


def _uten_spraakmerking(rad):
    # The core marks labels in another language with <span lang=…> (screen readers); otherwise the same text.
    return [LANG_SPAN.sub(r"\1", c) for c in rad]


# --- 1. Parity with the original modules ------------------------------------------------

@pytest.mark.parametrize("defn,modul,hendelse", PAR)
def test_samme_celler_som_originalen(defn, modul, hendelse):
    avvik, stat, ny, gl = sammenlign(defn, modul, hendelse)
    gjenstaar = []
    for hva, gammel, ny_rad in avvik:
        if defn == "teknisk" and hva.startswith("rad"):
            # Original: one column per P527 part, including qualification groups (bug). New: attempts only.
            gammel = gammel[:9] + gammel[13:]
        if isinstance(gammel, list) and isinstance(ny_rad, list):
            gammel, ny_rad = _uten_spraakmerking(gammel), _uten_spraakmerking(ny_rad)
            if defn == "stafett" and hva == "rad 1":
                # The original omits Norway's championship record. Compare the remaining badges.
                ny_rad[-1] = re.sub(r'^<abbr title="European Athletics Championships record" [^>]*>CR</abbr> ', "", ny_rad[-1])
            # Article title wins over a foreign-language label (core convention): Khristo vs Hristo Iliev
            ny_rad = [c.replace("|Khristo Iliev]]", "|Hristo Iliev]]") for c in ny_rad]
        if gammel != ny_rad:
            gjenstaar.append((hva, gammel, ny_rad))
    assert gjenstaar == []
    assert stat["getEntity"] == (True, False)  # new engine never loads whole entities


def test_kulestot_har_seks_forsok_og_ikke_kvalifiseringsgrupper():
    out, _ = kjor("Modul:Tabell/motor", "kule", ROOT / "wiki", args={"1": "teknisk"})
    hode = tabellrader(out)[0]
    assert hode == ["#", "Nasjon", "Utøver", "1", "2", "3", "4", "5", "6", "Resultat", "Merknad"]
    fabbri = tabellrader(out)[1]
    assert fabbri[3:10] == ["21,36", "21,78", "22,31", "X", "X", "X", "'''22,31'''"]


def test_nederland_faar_flagg_fra_foreldet_landkode():
    out, _ = kjor("Modul:Tabell/motor", "stafett", ROOT / "wiki", args={"1": "stafett"})
    assert "⟦flagg:NL→Nederland under EM i friidrett 2026|Nederland⟧" in out


def test_norsk_stafett_viser_mesterskapsrekord():
    out, _ = kjor("Modul:Tabell/motor", "stafett", ROOT / "wiki", args={"1": "stafett"})
    norge = next(row for row in tabellrader(out) if "Norge" in row[2])
    assert re.findall(r">([A-Z]+)</abbr>", norge[-1]) == ["CR", "NR", "EL"]


def test_dnf_i_heat_vises_som_merke_ikke_x():
    out, _ = kjor("Modul:Tabell/motor", "100m", ROOT / "wiki", args={"1": "semifinaler"})
    assert 'title="ikke fullført"' in out


def test_heat_titler_og_kun_riktig_klasse():
    out, _ = kjor("Modul:Tabell/motor", "100m", ROOT / "wiki", args={"1": "semifinaler"})
    titler = re.findall(r"'''(.+?)'''\s*<table", out)
    assert len(titler) == 3 and all("Semifinal Heat" in t for t in titler)


# --- 2. Safety and the engine itself ----------------------------------------------------------

def test_etiketter_og_merker_escapes():
    env = miljo("100m", ROOT / "wiki", allow_get_entity=False)
    store = env.store
    # The last athlete loses the article, so the (hostile) label is shown as text
    p710 = store.entities["Q140885764"]["claims"]["P710"]
    utover = p710[-1]["mainsnak"]["datavalue"]["value"]["id"]
    store.entities[utover]["labels"] = {"nb": {"language": "nb", "value": "{{Slett}}[[Kategori:X]]"}}
    store.entities[utover]["sitelinks"] = {}
    out = env.invoke("Modul:Tabell/motor", "vis", args={"1": "løp"}, parent_args={})
    assert "{{Slett}}" not in out and "[[Kategori:X]]" not in out
    assert "&#123;&#123;Slett}}" in out or "&#123;&#123;Slett&#125;&#125;" in out


def test_tom_tabell_gir_melding():
    env = miljo("100m", ROOT / "wiki", allow_get_entity=False)
    env.store.entities["Q140885764"]["claims"].pop("P710")
    out = env.invoke("Modul:Tabell/motor", "vis", args={"1": "løp"}, parent_args={})
    assert "Fant ingen «deltaker»-utsagn" in out


def test_arv_gir_heat_kolonner_og_eget_filter():
    env = miljo("100m", ROOT / "wiki", allow_get_entity=False)
    dok = env.invoke("Modul:Tabell/motor", "dok", args={"1": "innledende_heat"}, parent_args={})
    assert "P31 = Q58092637" in dok
    for kol in ("Nasjon", "Utøver", "Resultat"):
        assert f"| {kol} ||" in dok


def test_qid_parameter_overstyrer_siden():
    env = miljo("100m", ROOT / "wiki", allow_get_entity=False)
    out = env.invoke("Modul:Tabell/motor", "vis", args={"1": "stafett", "qid": "Q140967399"}, parent_args={})
    assert "Karsten Warholm" in out
