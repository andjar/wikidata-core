"""Core additions made while building the table engine (17.12.2026).

1. Shared snak/qualifier readers (Modul:WikidataKjerne/snak, re-exported by the core).
2. Formatter registry works on single snaks (qualifiers too), with domain formatters via opt.formatere.
3. utvalg can keep best rank for «alle» and sort by a qualifier (rows in tables).
4. Modul:WikidataKjerne/definisjon: arguments, item, inheritance and key checking for both engines.
5. rensAttributt and hentAlleUtsagn(…, { medForeldet = true }).
6. Number and duration formatting that keeps Wikidata's digits.
"""

from __future__ import annotations

from pathlib import Path

import pytest

from harness.fixtures import make_snak, make_statement
from harness.scribunto import ScribuntoEnv, WikibaseStore

ROOT = Path(__file__).resolve().parent.parent
ENHET = "http://www.wikidata.org/entity/"


def _env(store=None, **kw):
    return ScribuntoEnv(store=store or WikibaseStore(current_qid="Q1"), wiki_dir=ROOT / "wiki", page_title="Test", **kw)


def _mod(env, navn):
    return env.lua.globals().require(navn)


def _liste(lua_tabell):
    return [lua_tabell[i] for i in range(1, len(lua_tabell) + 1)] if lua_tabell is not None else []


# --- 1. Readers ------------------------------------------------------------------------------

def test_kvalifikatorlesere():
    env = _env()
    kjerne = _mod(env, "Modul:WikidataKjerne")
    st = env.to_lua(make_statement("P710", "wikibase-item", "Q10", qualifiers={
        "P2781": [make_snak("P2781", "quantity", "+189.62", unit=ENHET + "Q11574")],
        "P1552": [make_snak("P1552", "wikibase-item", "Q20"), make_snak("P1552", "wikibase-item", "Q21")],
        "P1352": [make_snak("P1352", "quantity", None, snaktype="novalue")],
    }))
    # first property present wins
    assert kjerne.snakBelop(kjerne.kvalifikator(st, env.to_lua(["P2043", "P2781"]))) == "189.62"
    assert kjerne.snakEnhet(kjerne.kvalifikator(st, "P2781")) == "Q11574"
    assert kjerne.snakTall(kjerne.kvalifikator(st, "P2781")) == pytest.approx(189.62)
    assert _liste(kjerne.kvalifikatorIder(st, "P1552")) == ["Q20", "Q21"]
    assert kjerne.kvalifikatorVerdi(st, "P1352") is None  # novalue
    assert len(kjerne.kvalifikatorer(st, "P9999")) == 0
    assert kjerne.snakId(st.mainsnak) == "Q10"


# --- 2. Formatter registry on single snaks -------------------------------------------------------

def test_formater_kvalifikatorer_og_domeneformatere():
    env = _env()
    formater = _mod(env, "Modul:WikidataKjerne/formater")

    def fmt(snak, navn, **opt):
        r = formater.formaterSnak(env.to_lua(snak), navn, env.to_lua(opt))
        return r.tekst if r is not None else None

    tid = lambda v: make_snak("P2781", "quantity", v, unit=ENHET + "Q11574")
    assert fmt(tid("+9.58"), "varighet") == "9,58"
    assert fmt(tid("+189.62"), "varighet") == "3:09,62"
    assert fmt(tid("+7269"), "varighet") == "2:01:09,00"
    assert fmt(make_snak("P2043", "quantity", "+8.95", unit=ENHET + "Q11573"), "mengde") == "8,95 m"
    assert fmt(make_snak("P2043", "quantity", "+20.30"), "tall") == "20,30"
    assert fmt(make_snak("P2043", "quantity", "+20.8"), "tall", desimaler=2) == "20,80"

    # a domain formatter goes before the registry, with the same signature
    dom = env.lua.eval("{ tall = function(sn, opt) return 'domene' end }")
    r = formater.formaterSnak(env.to_lua(make_snak("P1", "quantity", "+1")), "tall", env.lua.eval("function(d) return { formatere = d } end")(dom))
    assert r.tekst == "domene"
    assert formater.finn("finnes_ikke", None) is None


def test_usikkerhet_gjelder_bare_hovedverdien():
    env = _env()
    formater = _mod(env, "Modul:WikidataKjerne/formater")
    st = env.to_lua(make_statement("P569", "time", "+1850-00-00T00:00:00Z", precision=9, qualifiers={
        "P1480": [make_snak("P1480", "wikibase-item", "Q5727902")],
        "P585": [make_snak("P585", "time", "+1900-00-00T00:00:00Z", precision=9)],
    }))
    hoved = formater.formaterUtsagn(st, "dato", env.to_lua({"datoLenke": False})).tekst
    kval = formater.formaterSnak(st.qualifiers.P585[1], "dato", env.lua.eval("function(s) return { utsagn = s, datoLenke = false } end")(st)).tekst
    assert hoved.startswith("ca.") and "1850" in hoved
    assert kval == "1900"


# --- 3. utvalg: best rank + sorting ----------------------------------------------------------

def test_utvalg_rang_og_sortering():
    store = WikibaseStore(current_qid="Q1")
    plass = lambda n: {"P1352": [make_snak("P1352", "quantity", n)]} if n is not None else {}
    store.add_entity("Q1", claims={"P710": [
        make_statement("P710", "wikibase-item", "Q11", qualifiers=plass("+3"), statement_id="a"),
        make_statement("P710", "wikibase-item", "Q12", qualifiers=plass(None), statement_id="b"),
        make_statement("P710", "wikibase-item", "Q13", qualifiers=plass("+10"), statement_id="c"),
        make_statement("P710", "wikibase-item", "Q14", qualifiers=plass("+1"), statement_id="d"),
        make_statement("P710", "wikibase-item", "Q15", qualifiers=plass("+2"), statement_id="e", rank="deprecated"),
    ]})
    env = _env(store)
    utvalg = _mod(env, "Modul:WikidataKjerne/utvalg")
    kjerne = _mod(env, "Modul:WikidataKjerne")
    spec = env.to_lua({"property": "P710", "velg": "alle", "rang": "beste",
                       "sorter": {"kvalifikator": "P1352", "tall": True}})
    gr = utvalg.utvalg("Q1", spec)
    ider = [kjerne.snakId(s.mainsnak) for s in _liste(gr[1].utsagn)]
    assert ider == ["Q14", "Q11", "Q13", "Q12"]  # numeric (10 after 3), empty last, deprecated out
    assert ("Q1", "C.P710") in store.entity_usage


# --- 4. definisjon -------------------------------------------------------------------------------

def test_valider_finner_skrivefeil():
    env = _env()
    d = _mod(env, "Modul:WikidataKjerne/definisjon")
    tabell = _mod(env, "Modul:Tabell/motor")
    feil = env.lua.eval("""{ rader = { egenskap = 'P710' }, kolonner = {
        { id = 'a', verdi = { kvalifkator = 'P1352' } },
        { id = 'b', verdi = { kvalifikator = 'P1', velg = 'noen' }, justering = 'høyre' },
        'tull' } }""")
    pr = _liste(d.valider(feil, tabell.SKJEMA, "x"))
    assert "x: kolonner[1].verdi: ukjent nøkkel «kvalifkator»" in pr
    assert any("velg: ukjent verdi «noen»" in p for p in pr)
    assert any("justering: ukjent verdi «høyre»" in p for p in pr)
    assert any("kolonner[3]: skal være tabell" in p for p in pr)


def test_last_arv_sirkel_og_dybde():
    env = _env()
    env.lua.execute("""
        package.preload['Modul:Test/a'] = function() return { arver = 'b', x = 1, liste = { 9 } } end
        package.preload['Modul:Test/b'] = function() return { y = 2, liste = { 1, 2 }, kart = { p = 1, q = 2 } } end
        package.preload['Modul:Test/c'] = function() return { arver = 'c' } end
    """)
    d = _mod(env, "Modul:WikidataKjerne/definisjon")
    res = d.last("Modul:Test/", "a")[0] if False else env.lua.eval("function(d) return (d.last('Modul:Test/', 'a')) end")(d)
    assert res.x == 1 and res.y == 2 and res.arver is None
    assert _liste(res.liste) == [9]  # lists are replaced, not merged
    ok, msg = env.lua.eval("function(d) return pcall(d.last, 'Modul:Test/', 'c') end")(d)
    assert not ok and "Sirkulær arv" in msg
    ok, msg = env.lua.eval("function(d) return pcall(d.last, 'Modul:Test/', 'a', { maksArv = 0 }) end")(d)
    assert not ok and "For dyp arv" in msg


def test_argumenter_og_element():
    env = _env(WikibaseStore(current_qid="Q42"))
    d = _mod(env, "Modul:WikidataKjerne/definisjon")
    frame = env._make_frame(args={"1": "løp", "a": " x "}, parent_args={"1": "Q7", "a": "y", "tom": "  ", "b": "z"})
    args, ukjente = env.lua.eval("function(d, f) return d.lesArgumenter(f, { kjente = { a = true }, posisjonelle = true }) end")(d, frame)
    assert args.a == "y" and args.tom is None and args[1] == "Q7"
    assert _liste(ukjente) == ["b"]
    qid, info = d.finnElement(frame, args, env.to_lua({"posisjon": True}))
    assert qid == "Q7" and info.egendefinert
    qid, info = d.finnElement(frame, env.to_lua({"qid": "tull"}))
    assert qid is None and info.ugyldig == "tull"
    qid, info = d.finnElement(frame, env.to_lua({}))
    assert qid == "Q42" and not info.egendefinert


def test_alle_definisjoner_er_feilfrie():
    env = _env()
    tabell = _mod(env, "Modul:Tabell/motor")
    infoboks = _mod(env, "Modul:Infoboks/motor")
    for navn in ["løp", "stafett", "teknisk", "heat", "semifinaler", "innledende_heat", "verv", "befolkning", "ordførere"]:
        _, _, problemer = tabell.lastDefinisjon(navn)
        assert _liste(problemer) == [], navn
    for navn in ["biografi", "forfatter", "person_med_verv", "norsk_kommune"]:
        _, _, problemer = infoboks.losSkjema(navn, "politiker, forfatter")
        assert _liste(problemer) == [], navn


def test_feil_i_definisjon_vises_i_forhandsvisning_og_dok():
    env = _env()
    env.lua.execute("""
        package.preload['Modul:Tabell/test_feil'] = function() return {
            rader = { egenskap = 'P710' }, sorter = 'plass',
            kolonner = { { id = 'utøver', verdi = { hoved = true }, format = 'lnke' } },
        } end
    """)
    env.invoke("Modul:Tabell/motor", "vis", args={"1": "test_feil", "qid": "Q1"}, parent_args={})
    assert any("ukjent format «lnke»" in w for w in env.warnings)
    assert any("sorter: ingen kolonne med id «plass»" in w for w in env.warnings)
    dok = env.invoke("Modul:Tabell/motor", "dok", args={"1": "test_feil"}, parent_args={})
    assert "Definisjonen har 2 feil" in dok


def test_skrivefeil_i_infoboksskjema_gir_advarsel():
    env = _env()
    env.lua.execute("""
        package.preload['Modul:Infoboks/test_feil'] = function() return {
            malNavn = 'Infoboks test', rader = { { id = 'x', label = 'X', param = 'x', lable = 'feil' } },
        } end
    """)
    env.invoke("Modul:Infoboks/motor", "vis", args={"1": "test_feil"}, parent_args={})
    assert any("ukjent nøkkel «lable»" in w for w in env.warnings)


# --- 5. Attribute escaping and deprecated statements ---------------------------------------------

def test_rens_attributt_og_foreldet_rang():
    store = WikibaseStore(current_qid="Q55")
    store.add_entity("Q55", claims={"P297": [make_statement("P297", "external-id", "NL", rank="deprecated")]})
    env = _env(store)
    kjerne = _mod(env, "Modul:WikidataKjerne")
    assert kjerne.rensAttributt('a"b<c>&') == "a&quot;b&lt;c&gt;&amp;"
    assert len(kjerne.hentAlleUtsagn("Q55", "P297")) == 0
    alle = kjerne.hentAlleUtsagn("Q55", "P297", env.to_lua({"medForeldet": True}))
    assert len(alle) == 1 and kjerne.snakVerdi(alle[1].mainsnak) == "NL"


# --- 6. Numbers -----------------------------------------------------------------------------------

@pytest.mark.parametrize("inn,opt,ut", [
    ("+20.30", None, "20,30"),
    ("12345.5", None, "12\u00a0345,5"),
    ("1234", None, "1234"),
    ("-0.5", None, "−0,5"),
    ("20.8", {"desimaler": 2}, "20,80"),
    (3.0, None, "3"),
    ("abc", None, None),
])
def test_formater_tall(inn, opt, ut):
    env = _env()
    kjerne = _mod(env, "Modul:WikidataKjerne")
    assert kjerne.formaterTall(inn, env.to_lua(opt) if opt else None) == ut


# --- Round 6: durations in other units, sort keys, format names in infobox schemas -------------------

@pytest.mark.parametrize("enhet,ut", [("Q11574", "2,00"), ("Q7727", "2:00,00"), ("Q25235", "2:00:00,00"), ("Q11573", None), (None, "2,00")])
def test_varighet_regner_om_enheter(enhet, ut):
    env = _env()
    formater = _mod(env, "Modul:WikidataKjerne/formater")
    snak = make_snak("P2047", "quantity", "+2", unit=(ENHET + enhet) if enhet else "1")
    r = formater.formaterSnak(env.to_lua(snak), "varighet", None)
    assert (r.tekst if r is not None else None) == ut


def test_ukjent_format_i_infoboksskjema_gir_advarsel():
    env = _env()
    env.lua.execute("""
        package.preload['Modul:Infoboks/test_format'] = function() return {
            rader = { { id = 'x', label = 'X', param = 'x', wikidata = { property = 'P1', format = 'lnke' } } },
        } end
    """)
    env.invoke("Modul:Infoboks/motor", "vis", args={"1": "test_format"}, parent_args={})
    assert any("ukjent format «lnke»" in w for w in env.warnings)
