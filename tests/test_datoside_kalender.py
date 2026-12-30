"""Tests for Datoside Julian/Gregorian transition, computus, Norwegian holidays, Primstaven, and enrichments."""

from __future__ import annotations

import pytest

from harness.fixtures import make_snak, make_statement
from harness.indeks import events
from harness.scribunto import ScribuntoEnv, WikibaseStore


def _render_day(day: str, rows: str | None = None, store: WikibaseStore | None = None, **args):
    rows = rows if rows is not None else events(day, "")
    env = ScribuntoEnv(store=store or WikibaseStore(), pages={f"Mal:Wikidataindeks/v1/dato/{day}": rows})
    return env.invoke("Modul:Datoside", "side", parent_args={"dato": day, **args}), env


def test_norway_1700_calendar_cutoff_navigation_and_day_counts():
    env = ScribuntoEnv()
    kal = env.lua.globals().require("Modul:Datoside/kalender")

    # Last Julian day in Denmark-Norway was 18 Feb 1700; next day was 1 Mar 1700
    assert kal.erJuliansk(1700, 2, 18) is True
    assert kal.erJuliansk(1700, 3, 1) is False
    assert kal.skiftDag(1700, 2, 18, 1) == (1700, 3, 1)
    assert kal.skiftDag(1700, 3, 1, -1) == (1700, 2, 18)

    # Skipped days Feb 19..28 1700 are rejected
    assert kal.erHoppetOver(1700, 2, 19) is True
    assert kal.erHoppetOver(1700, 2, 28) is True
    assert kal.erHoppetOver(1700, 2, 18) is False
    assert kal.erHoppetOver(1700, 3, 1) is False

    # 1700 had 355 days in Denmark-Norway; 1 Mar 1700 was day 50
    assert kal.dagerIAaret(1700) == 355
    assert kal.dagIAaret(1700, 2, 18, True) == 49
    assert kal.dagIAaret(1700, 3, 1, False) == 50

    out_jul, _ = _render_day("1700-02-18")
    assert "den julianske kalenderen" in out_jul
    assert "1. mars 1700" in out_jul

    out_greg, _ = _render_day("1700-03-01")
    assert "den gregorianske kalenderen" in out_greg
    assert "18. februar 1700" in out_greg

    out_skip, _ = _render_day("1700-02-20")
    assert 'class="error"' in out_skip


def test_easter_computus_and_historical_holidays():
    env = ScribuntoEnv()
    kal = env.lua.globals().require("Modul:Datoside/kalender")

    # Known Gregorian Easter dates
    assert kal.paaskedag(2024, False) == (3, 31)
    assert kal.paaskedag(2025, False) == (4, 20)
    # Known Julian Easter date (1900: 9 April Julian = 22 April Gregorian)
    assert kal.paaskedag(1900, True) == (4, 9)

    # 3. påskedag existed until 1770
    m1750, d1750 = kal.paaskedag(1750, False)
    y2, m2, d2 = kal.skiftDag(1750, m1750, d1750, 1)
    y3, m3, d3 = kal.skiftDag(y2, m2, d2, 1)
    md1750 = kal.merkedager(y3, m3, d3, False)
    assert any("3. påskedag" in h.navn for h in md1750.helligdager.values())

    m1775, d1775 = kal.paaskedag(1775, False)
    y2, m2, d2 = kal.skiftDag(1775, m1775, d1775, 1)
    y3, m3, d3 = kal.skiftDag(y2, m2, d2, 1)
    md1775 = kal.merkedager(y3, m3, d3, False)
    assert not any("3. påskedag" in h.navn for h in md1775.helligdager.values())


def test_norwegian_fixed_holidays_and_primstav():
    out_1810, _ = _render_day("1810-05-17")
    assert "Grunnlovsdagen" not in out_1810 and "Dagen var" not in out_1810

    out_1814, _ = _render_day("1814-05-17")
    assert "Grunnlovsdagen" in out_1814 or "Dagen var" in out_1814

    out_1940, _ = _render_day("1940-05-01")
    assert "Arbeidernes internasjonale kampdag" not in out_1940

    out_1947, _ = _render_day("1947-05-01")
    assert "Arbeidernes internasjonale kampdag" in out_1947 or "1. mai" in out_1947

    out_jule, _ = _render_day("2024-12-25")
    assert "1. juledag" in out_jule

    out_olsok, _ = _render_day("2024-07-29")
    assert "primstaven" in out_olsok.lower() and "olsok" in out_olsok.lower()

    out_hidden, _ = _render_day("2024-07-29", merkedager="nei")
    assert "primstaven" not in out_hidden.lower()


def test_iso_week_default_from_1973_and_recurring_date_link():
    out_1972, _ = _render_day("1972-01-03")
    assert "i uke " not in out_1972
    assert "[[3. januar|årsdag]]" in out_1972
    assert "den gregorianske kalenderen" not in out_1972
    assert ", med 363 dager igjen av året." in out_1972

    out_no_nav, _ = _render_day("1972-01-03", navigasjon="nei")
    assert "[[3. januar|årsdag]]" not in out_no_nav
    assert "''Se også [[3. januar]].''" in out_no_nav

    out_1799, _ = _render_day("1799-05-01")
    assert "etter [[den gregorianske kalenderen]]" in out_1799
    out_1800, _ = _render_day("1800-05-01")
    assert "den gregorianske kalenderen" not in out_1800

    out_1973, _ = _render_day("1973-01-01")
    assert "i uke 1" in out_1973
    assert "[[1. januar|årsdag]]" in out_1973
    assert "[[Kategori:1973|01-01]]" in out_1973
    assert "[[Kategori:Datosider|1973-01-01]]" in out_1973

    out_hide, _ = _render_day("1973-01-01", uke="nei")
    assert "i uke " not in out_hide


def test_wikidata_merkedager_index_dedup_and_year_bounds():
    from harness.indeks import relation

    store = WikibaseStore()
    store.add_entity("Q2414", labels={"nb": "14. mars"}, sitelinks={"nowiki": "14. mars"})
    store.add_entity("Q179736", labels={"nb": "Pi-dagen"}, sitelinks={"nowiki": "Pi-dagen"}, claims={
        "P837": [make_statement("P837", "wikibase-item", "Q2414")],
        "P571": [make_statement("P571", "time", "+1988-00-00", precision=9)],
    })
    store.add_entity("Q2790", labels={"nb": "29. juli"}, sitelinks={"nowiki": "29. juli"})
    store.add_entity("Q279006", labels={"nb": "olsok"}, sitelinks={"nowiki": "Olsok"}, claims={
        "P837": [make_statement("P837", "wikibase-item", "Q2790")],
    })
    store.add_entity("Q999001", labels={"nb": "Fiktiv dag"}, sitelinks={"nowiki": "Fiktiv dag"}, claims={
        "P837": [make_statement("P837", "wikibase-item", "Q2790")],
        "P571": [make_statement("P571", "time", "+1990-00-00", precision=9)],
        "P576": [make_statement("P576", "time", "+2020-00-00", precision=9)],
    })
    merkedager_page = (
        relation("Q2414", "P837", "Q179736")
        + "\n"
        + relation("Q2790", "P837", "Q279006 Q999001")
    )

    def render(day: str, extra_pages: dict[str, str] | None = None, **args):
        pages = {f"Mal:Wikidataindeks/v1/dato/{day}": events(day, "")}
        if extra_pages is not None:
            pages.update(extra_pages)
        env = ScribuntoEnv(store=store, pages=pages)
        return env.invoke("Modul:Datoside", "side", parent_args={"dato": day, **args})

    # Active after start year (1988)
    out_pi = render("2024-03-14", {"Mal:Wikidataindeks/v1/merkedager": merkedager_page})
    assert "Merkedag: [[Pi-dagen]]." in out_pi

    # Hidden before start year
    out_old = render("1980-03-14", {"Mal:Wikidataindeks/v1/merkedager": merkedager_page})
    assert "Pi-dagen" not in out_old

    # Olsok is in kalender.json -> not duplicated; Q999001 active in 2000, gone in 2024
    out_2000 = render("2000-07-29", {"Mal:Wikidataindeks/v1/merkedager": merkedager_page})
    assert "primstaven" in out_2000.lower()
    assert out_2000.lower().count("olsok") == 2  # [[Olsok|olsok]] once, not repeated
    assert "Annen merkedag: [[Fiktiv dag]]." in out_2000

    out_2024 = render("2024-07-29", {"Mal:Wikidataindeks/v1/merkedager": merkedager_page})
    assert "Fiktiv dag" not in out_2024
    assert "Annen merkedag" not in out_2024

    # merkedager=nei hides Wikidata merkedager too
    out_nei = render("2024-03-14", {"Mal:Wikidataindeks/v1/merkedager": merkedager_page}, merkedager="nei")
    assert "Pi-dagen" not in out_nei

    # Missing merkedager index page does not fail or add error category
    out_missing = render("2024-03-14")
    assert "Wikidataindekser med feil" not in out_missing
    assert "Pi-dagen" not in out_missing

    # Malformed merkedager page adds maintenance category without breaking page
    out_bad = render("2024-03-14", {"Mal:Wikidataindeks/v1/merkedager": "ugyldig innhold"})
    assert "[[Kategori:Wikidataindekser med feil]]" in out_bad


def test_transition_era_calendar_tag_and_work_creator_and_p575():
    store = WikibaseStore()
    store.add_entity("Q10", labels={"nb": "Henrik Ibsen"}, sitelinks={"nowiki": "Henrik Ibsen"})
    store.add_entity("Q11", labels={"nb": "Et dukkehjem"}, sitelinks={"nowiki": "Et dukkehjem"}, claims={
        "P31": [make_statement("P31", "wikibase-item", "Q7725634")],
        "P50": [make_statement("P50", "wikibase-item", "Q10")],
        "P577": [make_statement("P577", "time", "+1879-12-04")],
    })
    out_work, _ = _render_day("1879-12-04", events("1879-12-04", "Q11@P577", "Q7725634"), store)
    assert "Et dukkehjem]] av [[Henrik Ibsen" in out_work and "ble utgitt" in out_work

    # Julian event on a Gregorian transition-era date (1850) gets (jul.) tag
    store2 = WikibaseStore()
    jul_st = make_statement("P585", "time", "+1850-06-15")
    jul_st["mainsnak"]["datavalue"]["value"]["calendarmodel"] = "http://www.wikidata.org/entity/Q1985786"
    store2.add_entity("Q20", labels={"nb": "Russisk hendelse"}, claims={
        "P31": [make_statement("P31", "wikibase-item", "Q1656682")],
        "P585": [jul_st],
    })
    out_jul_ev, _ = _render_day("1850-06-15", events("1850-06-15", "Q20@P585", "Q1656682"), store2)
    assert "(jul.)" in out_jul_ev

    # P575 discovery phrase
    store3 = WikibaseStore()
    store3.add_entity("Q30", labels={"nb": "Ny komet"}, claims={
        "P31": [make_statement("P31", "wikibase-item", "Q35120")],
        "P575": [make_statement("P575", "time", "+1995-07-23")],
    })
    out_disc, _ = _render_day("1995-07-23", events("1995-07-23", "Q30@P575", "Q35120"), store3)
    assert "ble oppdaget" in out_disc
