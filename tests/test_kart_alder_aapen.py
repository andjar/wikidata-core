"""Open periods, infobox maps and coordinates, alt text for Wikidata images and age with a local death date."""

from __future__ import annotations

import re

import pytest

from harness.fixtures import make_ref, make_snak as sn, make_statement as st
from harness.scribunto import ScribuntoEnv, WikibaseStore
from test_samlinger import BASE, environment, membership, render

OPEN = dict(BASE, **{"åpen_slutt": "ja"})
NOVALUE = sn("P582", "time", snaktype="novalue")
EARTH = "http://www.wikidata.org/entity/Q2"


# Open periods ---------------------------------------------------------------------------------------

def test_no_value_end_date_is_ongoing_only_when_the_recipe_says_so():
    env = environment([membership("9", start="2018-01-01", end=NOVALUE)])
    assert render(env, BASE, elementer="Q2", dato="2020-06-01") == "Ingen treff."
    env = environment([membership("9", start="2018-01-01", end=NOVALUE)])
    out = render(env, OPEN, elementer="Q2", dato="2020-06-01")
    assert "Ada" in out and "UNIQ--ref" in out and not env.warnings


@pytest.mark.parametrize("end", [None, sn("P582", "time", snaktype="somevalue"), [NOVALUE, NOVALUE]])
def test_missing_or_unknown_end_date_is_still_unresolved(end):
    env = environment([membership("9", start="2018-01-01", end=end)])
    assert render(env, OPEN, elementer="Q2", dato="2020-06-01") == "Ingen treff."
    assert env.warnings


def test_open_period_cannot_prove_a_future_date():
    env = environment([membership("9", start="2018-01-01", end=NOVALUE)])
    assert render(env, OPEN, elementer="Q2", dato="2999-01-01") == "Ingen treff."
    assert env.warnings


def test_open_period_respects_start_and_overlap_rules():
    env = environment([membership("9", start="2018-01-01", end=NOVALUE)])
    assert render(env, OPEN, elementer="Q2", dato="2017-06-01") == "Ingen treff."
    for rule, params, hit in [
        ("overlapper", dict(fra="2010-01-01", til="2019-01-01"), True),
        ("i_periode", dict(fra="2019-01-01", til="2020-01-01"), True),
        ("i_periode", dict(fra="2017-01-01", til="2020-01-01"), False),
    ]:
        env = environment([membership("9", start="2018-01-01", end=NOVALUE)])
        out = render(env, dict(OPEN, tidsregel=rule), elementer="Q2", **params)
        assert ("Ada" in out) is hit, rule


@pytest.mark.parametrize("args", [
    {"åpen_slutt": "kanskje"}, {"åpen_slutt": "ja", "tidsregel": "siste_før"}, {"åpen_slutt": "ja", "tidsregel": None},
])
def test_open_period_setting_is_validated(args):
    recipe = {k: v for k, v in {**BASE, **args}.items() if v is not None}
    env = environment([membership("9")])
    assert 'class="error"' in render(env, recipe, elementer="Q2", dato="2018-06-01")


def test_open_period_is_documented_on_the_template_page():
    env = environment([membership("9")])
    assert "pågående periode" in render(env, dict(OPEN, visning="dok"))


# Maps and coordinates -------------------------------------------------------------------------------

def coordinates(lat=59.9133, lon=10.7389, globe=EARTH, sourced=True):
    refs = [make_ref({"P854": sn("P854", "url", "https://example.org/k")})] if sourced else []
    stmt = st("P625", "globe-coordinate", "x", references=refs)
    stmt["mainsnak"]["datavalue"] = {"type": "globecoordinate", "value": {
        "latitude": lat, "longitude": lon, "precision": 0.0001, "globe": globe}}
    return stmt


def municipality(claims=None):
    store = WikibaseStore(current_qid="Q1")
    store.add_entity("Q1", labels={"nb": "Oslo"}, claims=claims or {"P625": [coordinates()]})
    return ScribuntoEnv(store=store)


def show(env, **params):
    return env.invoke("Modul:Infoboks/motor", "vis", args={"1": "norsk_kommune"}, parent_args=params)


def maps(env):
    return [attrs for tag, _, attrs in env.strip_markers.values() if tag == "mapframe"]


def test_coordinates_and_interactive_map_from_wikidata():
    env = municipality()
    out = show(env)
    assert "59° 54′ 48″ N, 10° 44′ 20″ Ø" in out
    row = re.search(r'ib-rad--koordinater.*?</tr>', out).group(0)
    assert "UNIQ--ref" in row
    [attrs] = maps(env)
    assert attrs["latitude"] == "59.9133" and attrs["zoom"] == "8" and attrs["frameless"] == "1"


@pytest.mark.parametrize("params,expected", [
    ({"koordinater": "60.39, 5.32"}, "60° 23′ 24″ N, 5° 19′ 12″ Ø"),
    ({"koordinater": "59°54′48″N 10°44′20″Ø"}, "59° 54′ 48″ N, 10° 44′ 20″ Ø"),
    ({"koordinater": "33°51′S 151°12′E"}, "33° 51′ 0″ S, 151° 12′ 0″ Ø"),
    ({"lat": "63,43", "long": "10,40"}, "63° 25′ 48″ N, 10° 24′ 0″ Ø"),
])
def test_local_coordinates_win_and_have_no_wikidata_footnote(params, expected):
    env = municipality()
    out = show(env, **params)
    assert expected in out
    row = re.search(r'ib-rad--koordinater.*?</tr>', out).group(0)
    assert "UNIQ--ref" not in row


def test_hide_map_or_coordinates_separately():
    env = municipality()
    out = show(env, kart="nei")
    assert "ib-rad--koordinater" in out and not maps(env)
    env = municipality()
    out = show(env, koordinater="uten")
    assert "ib-rad--koordinater" not in out and not maps(env)


def test_invalid_local_coordinates_warn_and_show_nothing():
    env = municipality()
    out = show(env, koordinater="91, 10")
    assert "ib-rad--koordinater" not in out and not maps(env)
    assert any("koordinater" in w for w in env.warnings)


def test_own_map_file_with_caption_replaces_the_interactive_map():
    env = municipality()
    out = show(env, kart="Fil:Norway location map.svg", karttekst="Oslo i Norge")
    assert "[[Fil:Norway location map.svg|frameless|upright=1.1|alt=Oslo i Norge]]" in out
    assert "Oslo i Norge</div>" in out and not maps(env)


def test_strict_sourcing_and_other_globes():
    env = municipality({"P625": [coordinates(sourced=False)]})
    assert "ib-rad--koordinater" in show(env)
    env = municipality({"P625": [coordinates(sourced=False)]})
    assert "ib-rad--koordinater" not in show(env, kun_kildebelagt="ja") and not maps(env)
    env = municipality({"P625": [coordinates(globe="http://www.wikidata.org/entity/Q405")]})
    assert "ib-rad--koordinater" not in show(env) and not maps(env)


def test_map_parameters_are_known_and_in_templatedata():
    env = municipality()
    show(env, zoom="5", karttekst="x")
    assert not any("Ukjent parameter" in w for w in env.warnings)
    motor = env.lua.globals().require("Modul:Infoboks/motor")
    data = motor.templatedataData("norsk_kommune")
    assert data["maps"]["wikidata"]["P625"] == "koordinater"
    assert data["params"]["zoom"]["type"] == "number"


def test_recipe_can_add_a_map_to_a_building_box():
    env = municipality()
    out = env.invoke("Modul:WikidataOppskrift", "infoboks",
                     args={"grunnlag": "bygning", "felt1": "arkitekt", "felt2": "kart"}, parent_args={})
    assert "ib-rad--koordinater" in out and maps(env)[0]["zoom"] == "15"


# Alt text -------------------------------------------------------------------------------------------

def picture(caption=None):
    quals = {"P2096": sn("P2096", "monolingualtext", caption, language="nb")} if caption else None
    return st("P18", "commons-media", "Oslo rådhus.jpg", qualifiers=quals)


@pytest.mark.parametrize("caption,params,expected", [
    # The caption is shown under the image, so the alt text names the subject instead of repeating it.
    ("Rådhuset sett fra fjorden", {}, "alt=Oslo]]"),
    (None, {}, "alt=Oslo]]"),
    ("Rådhuset", {"alt": "Eget alternativ"}, "alt=Eget alternativ"),
])
def test_wikidata_image_gets_alt_text(caption, params, expected):
    env = municipality({"P18": [picture(caption)]})
    assert expected in show(env, **params)


def test_local_image_without_alt_is_left_alone():
    env = municipality({"P18": [picture("Rådhuset")]})
    out = show(env, bilde="Annet.jpg")
    assert "[[Fil:Annet.jpg|220px]]" in out


# Age with a local death date ------------------------------------------------------------------------

def person(birth="+1863-12-12T00:00:00Z"):
    store = WikibaseStore(current_qid="Q1")
    store.add_entity("Q1", labels={"nb": "Edvard"}, claims={
        "P31": [st("P31", "wikibase-item", "Q5")],
        "P569": [st("P569", "time", birth)],
    })
    return ScribuntoEnv(store=store)


def bio(env, **params):
    return env.invoke("Modul:Infoboks/motor", "vis", args={"1": "biografi"}, parent_args=params)


@pytest.mark.parametrize("death,birth_param,expected", [
    ("23. januar 1944", {}, "(80 år)"),
    ("11. desember 1944", {}, "(80 år)"),
    ("12. desember 1944", {}, "(81 år)"),
    ("23. januar 1944", {"født": "12. desember 1863"}, "(80 år)"),
])
def test_local_death_date_gives_age(death, birth_param, expected):
    out = bio(person(), død=death, **birth_param)
    row = re.search(r'ib-rad--dod.*?</tr>', out).group(0)
    assert expected in row


@pytest.mark.parametrize("death", ["1944", "januar 1944", "23. januar 1944 (80 år)", "ca. 23. januar 1944"])
def test_local_death_text_that_is_not_a_plain_full_date_gets_no_age(death):
    out = bio(person(), død=death)
    row = re.search(r'ib-rad--dod.*?</tr>', out).group(0)
    assert "år)" not in row.replace(death, "")


# TemplateStyles ------------------------------------------------------------------------------------

def test_stylesheet_avoids_var_in_properties_templatestyles_rejects():
    """css-sanitizer cannot validate var() in shorthands with several values, such as border-color."""
    from pathlib import Path
    css = (Path(__file__).parents[1] / "wiki/Modul/Infoboks/styles.css").read_text(encoding="utf-8")
    bad = re.findall(r"^\s*(border-(?:color|width|style)|margin|padding|inset)\s*:[^;]*var\(", css, re.M)
    assert not bad, bad
