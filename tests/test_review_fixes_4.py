"""Regression tests from the December 2026 code review."""

from __future__ import annotations

from harness.fixtures import make_ref, make_snak, make_statement
from harness.scribunto import ScribuntoEnv, WikibaseStore, from_lua

GREGORIAN = "http://www.wikidata.org/entity/Q1985727"
JULIAN = "http://www.wikidata.org/entity/Q1985786"


def _env():
    store = WikibaseStore(current_qid="Q1")
    store.add_entity("Q1", labels={"nb": "Test"})
    return ScribuntoEnv(store=store)


def test_wikidata_url_cannot_inject_wikitext_into_ref():
    env = _env()
    kilde = env.lua.globals().require("Modul:WikidataKjerne/kilde")
    evil = "https://example.org/a]''x''[[Kategori:Injisert]]{{Mal}}|<b>"
    ref = make_ref({
        "P854": make_snak("P854", "url", evil),
        "P1065": make_snak("P1065", "url", evil + "/arkiv"),
    })
    sitat = kilde.byggSitat(env.to_lua(ref), env.to_lua({"qid": "Q1", "pid": "P569"}))["sitat"]
    url_part = sitat.split("<span")[0]
    for bad in ("[[Kategori", "{{", "''x''", "]''", "|<b>"):
        assert bad not in url_part, bad
    assert "https://example.org/a%5D%27%27x%27%27%5B%5BKategori:Injisert%5D%5D%7B%7BMal%7D%7D%7C%3Cb%3E" in url_part


def test_url_formatter_encodes_braces_and_pipes():
    env = _env()
    formater = env.lua.globals().require("Modul:WikidataKjerne/formater")
    snak = make_snak("P856", "url", "https://example.org/{{x}}|y")
    res = formater.formaterSnak(env.to_lua(snak), "url", env.to_lua({}))
    assert "{{" not in res["tekst"].split(" ")[0]
    assert res["tekst"].startswith("[https://example.org/%7B%7Bx%7D%7D%7Cy ")


def test_unknown_end_date_is_not_current():
    env = _env()
    utvalg = env.lua.globals().require("Modul:WikidataKjerne/utvalg")
    ended_unknown = make_statement("P131", "wikibase-item", "Q10")
    ended_unknown["qualifiers"] = {"P582": [{"snaktype": "somevalue", "property": "P582", "datatype": "time"}]}
    explicitly_open = make_statement("P131", "wikibase-item", "Q11")
    explicitly_open["qualifiers"] = {"P582": [{"snaktype": "novalue", "property": "P582", "datatype": "time"}]}
    plain = make_statement("P131", "wikibase-item", "Q12")
    spec = env.to_lua({"property": "P131", "hvor": {"P582": False}, "velg": "alle"})
    out = from_lua(utvalg.utvalg("Q1", spec, env.to_lua([ended_unknown, explicitly_open, plain])))
    ids = [s["mainsnak"]["datavalue"]["value"]["id"] for g in out for s in g["utsagn"]]
    assert ids == ["Q11", "Q12"]

    spec_true = env.to_lua({"property": "P131", "hvor": {"P582": True}, "velg": "alle"})
    out = from_lua(utvalg.utvalg("Q1", spec_true, env.to_lua([ended_unknown, explicitly_open, plain])))
    assert [s["mainsnak"]["datavalue"]["value"]["id"] for g in out for s in g["utsagn"]] == ["Q10"]


def test_age_at_death_across_calendar_models():
    env = _env()
    dato = env.lua.globals().require("Modul:WikidataKjerne/dato")
    # Julian 1 Jan 1900 is Gregorian 13 Jan 1900
    g = from_lua(dato.julianskTilGregoriansk(1900, 1, 1))
    assert (g["year"], g["month"], g["day"]) == (1900, 1, 13)
    born = env.to_lua({"time": "+1900-01-01T00:00:00Z", "precision": 11, "calendarmodel": JULIAN})
    # Died on the Gregorian day before the 50th birthday: still 49
    died = env.to_lua({"time": "+1950-01-12T00:00:00Z", "precision": 11, "calendarmodel": GREGORIAN})
    assert dato.beregnAlder(born, died) == 49
    died_birthday = env.to_lua({"time": "+1950-01-13T00:00:00Z", "precision": 11, "calendarmodel": GREGORIAN})
    assert dato.beregnAlder(born, died_birthday) == 50
    # Same calendar on both dates: unchanged behaviour
    born_g = env.to_lua({"time": "+1900-01-01T00:00:00Z", "precision": 11, "calendarmodel": GREGORIAN})
    assert dato.beregnAlder(born_g, died) == 50
