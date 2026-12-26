"""Tests for Phase 1A core bug fixes, helpers, and Phase 1B CSS sanitizer compliance."""

from __future__ import annotations

import re
from pathlib import Path

import pytest

from harness.scribunto import ScribuntoEnv

ROOT = Path(__file__).resolve().parent.parent


def test_er_gyldig_http_url_and_url_encode():
    env = ScribuntoEnv()
    kilde = env.lua.globals().require("Modul:WikidataKjerne/kilde")
    assert kilde.erGyldigHttpUrl("https://snl.no/Oslo") is True
    assert kilde.erGyldigHttpUrl("http://example.org/test") is True
    assert kilde.erGyldigHttpUrl("javascript:alert(1)") is False
    assert kilde.erGyldigHttpUrl("ftp://example.org/file") is False
    assert kilde.erGyldigHttpUrl("data:text/html,hi") is False
    assert kilde.erGyldigHttpUrl("") is False
    assert kilde.urlEncodeId("a b/c") == "a%20b/c"


def test_rens_filnavn_strips_prefixes_and_unsafe_chars():
    env = ScribuntoEnv()
    kjerne = env.lua.globals().require("Modul:WikidataKjerne")
    assert kjerne.rensFilnavn("Fil:Oslo_våpen.svg") == "Oslo_våpen.svg"
    assert kjerne.rensFilnavn("File:Example.jpg|thumb") == "Example.jpgthumb"
    assert kjerne.rensFilnavn("Image:Test [1].png") == "Test 1.png"
    assert kjerne.rensFilnavn("Kategori:Oslo", env.to_lua(["category", "kategori"])) == "Oslo"
    assert kjerne.rensFilnavn("Category:Norway", env.to_lua(["category", "kategori"])) == "Norway"
    assert kjerne.rensFilnavn("   ") is None


def test_samling_ider_empty_returns_empty_table():
    env = ScribuntoEnv()
    samling = env.lua.globals().require("Modul:WikidataKjerne/samling")
    res, err, _ = samling.finn("Q1", "P39", env.to_lua({"elementer": "   "}))
    assert res is not None and len(res) == 0 and err is None


def test_les_koordinater_rejects_invalid_and_accepts_norwegian_east():
    env = ScribuntoEnv()
    kart = env.lua.globals().require("Modul:Infoboks/felles/kart")
    assert kart.lesKoordinater("59-10, 10.5") is None
    assert kart.lesKoordinater("59°65′00″N, 10°44′20″Ø") is None
    assert kart.lesKoordinater("59°10′60″N, 10°44′20″Ø") is None
    lat, lon = kart.lesKoordinater("59°54′48″N, 10°44′20″Ø")
    assert pytest.approx(lat, rel=1e-4) == 59.913333
    assert pytest.approx(lon, rel=1e-4) == 10.738889


def test_domene_score_suffix_walking():
    env = ScribuntoEnv()
    kilde = env.lua.globals().require("Modul:WikidataKjerne/kilde")
    assert kilde.hentEgenskapMetadata("P4342").urlMal == "https://snl.no/$1"
    # Verify .no suffix score was raised to 4 in kildescore.json
    import json
    scores = json.loads((ROOT / "wiki/Modul/WikidataKjerne/data/kildescore.json").read_text(encoding="utf-8"))
    assert scores["domeneScore"]["no"] >= 4


def test_tabell_stylesheet_avoids_var_in_forbidden_properties():
    css = (ROOT / "wiki/Modul/Tabell/styles.css").read_text(encoding="utf-8")
    css = re.sub(r"/\*.*?\*/", "", css, flags=re.S)
    forbidden = ("border-color", "border-width", "border-style", "margin", "padding", "inset")
    for prop in forbidden:
        matches = re.findall(rf"\b{prop}\s*:[^;}}]*var\(", css)
        assert not matches, f"Forbidden var() inside {prop}: {matches}"
