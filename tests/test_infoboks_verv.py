"""Offices from P39, compared with the old office-holder box (Jens Stoltenberg, Q57665)."""

from __future__ import annotations

import re

import pytest

from harness.fixtures import make_ref, make_snak as sn, make_statement as st
from harness.scribunto import ScribuntoEnv, WikibaseStore

REF = [make_ref({"P854": sn("P854", "url", "https://www.stortinget.no/x")})]
MP = {"P768": "Q48408821", "P4100": "Q190219"}

LABELS = {
    "Q3734685": "Norges finansminister", "Q2334076": "Norges statsminister", "Q9045502": "stortingsrepresentant",
    "Q167662": "NATOs generalsekretær", "Q6866276": "Norges energiminister", "Q16147743": "statssekretær",
    "Q1553195": "partileder", "Q1210069": "daglig leder", "Q16159375": "vararepresentant til Stortinget",
    "Q139949599": "leder av Arbeidernes ungdomsfylking", "Q565507": "Den internasjonale sikkerhetskonferanse",
    "Q190219": "Arbeiderpartiet", "Q48408821": "Oslo valgdistrikt", "Q1769642": "Klima- og miljødepartementet",
    "Q67205869": "fast møtende vararepresentant", "Q3112161": "Thorbjørn Jaglands regjering",
    "Q2065336": "Jens Stoltenbergs første regjering", "Q1194915": "Jens Stoltenbergs andre regjering",
    "Q2121276": "Gro Harlem Brundtlands tredje regjering", "Q108870524": "Jonas Gahr Støres regjering",
    "Q207655": "Kjell Magne Bondevik", "Q291644": "Erna Solberg", "Q548001": "Trygve Slagsvold Vedum",
    "Q209611": "Thorbjørn Jagland", "Q467948": "Jonas Gahr Støre", "Q46052": "Anders Fogh Rasmussen",
    "Q57792": "Mark Rutte", "Q1538317": "Sigbjørn Johnsen", "Q1350183": "Gudmund Restad",
    "Q5450645": "Finn Kristensen", "Q446445": "Grete Faremo", "Q15564242": "Egil Knudsen",
    "Q3355561": "Turid Birkeland", "Q20": "Camilla Stoltenberg", "Q21": "Nini Stoltenberg",
    "Q22": "cand.oecon.", "Q23": "Arbeidernes ungdomsfylking",
}


def office(pos, start=None, end=None, sp=11, ep=11, **quals):
    q = {}
    if start:
        q["P580"] = sn("P580", "time", start, precision=sp)
    if end:
        q["P582"] = sn("P582", "time", end, precision=ep)
    for pid, value in quals.items():
        q[pid] = sn(pid, "wikibase-item", value)
    return st("P39", "wikibase-item", pos, qualifiers=q, references=REF)


STOLTENBERG_P39 = [
    office("Q3734685", "1996-10-25", "1997-10-17", P1365="Q1538317", P1366="Q1350183", P5054="Q3112161"),
    office("Q2334076", "2000-03-17", "2001-10-19", P1365="Q207655", P1366="Q207655", P5054="Q2065336"),
    office("Q2334076", "2005-10-17", "2013-10-16", P1365="Q207655", P1366="Q291644", P5054="Q1194915"),
    office("Q9045502", "1993-10-01", "1997-09-30", **MP),
    office("Q167662", "2014-10-01", "2024-10-01", P1365="Q46052", P1366="Q57792"),
    office("Q6866276", "1993-10-07", "1996-10-24", P1365="Q5450645", P1366="Q446445", P5054="Q2121276"),
    office("Q16159375", "1989", "1993", sp=9, ep=9, **MP),
    office("Q9045502", "1997-10-01", "2001-09-30", **MP),
    office("Q9045502", "2001-10-01", "2005-09-30", **MP),
    office("Q9045502", "2005-10-01", "2009-09-30", **MP),
    office("Q9045502", "2009-10-01", "2013-09-30", **MP),
    office("Q9045502", "2013-10-01", "2017-09-30", **MP),
    office("Q9045502", "1991-11-22", "1993-09-30", P2868="Q67205869", **MP),
    office("Q16147743", "1990-11-12", "1991-11-22", P5054="Q2121276", P2389="Q1769642"),
    office("Q1553195", "2002", "2014", sp=9, ep=9, P2389="Q190219", P1365="Q209611", P1366="Q467948"),
    office("Q1210069", "2024-02", None, sp=10, P2389="Q565507"),
    office("Q3734685", "2025-02-04", None, P1365="Q548001", P5054="Q108870524"),
    office("Q139949599", "1985", "1989", sp=9, ep=9, P1365="Q15564242", P1366="Q3355561"),
]


def render(claims, schema="person_med_verv", **params):
    store = WikibaseStore(current_qid="Q57665")
    for qid, label in LABELS.items():
        store.add_entity(qid, labels={"nb": label}, sitelinks={"nowiki": label})
    store.add_entity("Q57665", labels={"nb": "Jens Stoltenberg"},
                     claims={"P31": [st("P31", "wikibase-item", "Q5")], **claims})
    env = ScribuntoEnv(store=store)
    out = env.invoke("Modul:Infoboks/motor", "vis", args={"1": schema}, parent_args=params)
    return re.sub(r"\x7f'\"`UNIQ--ref-[^`]*`\"'\x7f", "[r]", out)


def rows(html):
    """(class, plain text) for every table row, links reduced to their text."""
    out = []
    for m in re.finditer(r'<tr class="([^"]*)">(.*?)</tr>', html):
        text = re.sub(r"\[\[(?:[^|\]]*\|)?([^\]]*)\]\]", r"\1", re.sub(r"<[^>]+>", " ", m.group(2)))
        out.append((m.group(1), " ".join(text.split())))
    return out


def texts(html, cls):
    return [t for c, t in rows(html) if c.startswith(cls)]


def test_no_office_is_dropped_and_the_rest_are_listed_under_show_more():
    html = render({"P39": STOLTENBERG_P39})
    heads = texts(html, "ib-verv-hode")
    assert heads == [
        "Norges finansminister", "daglig leder i Den internasjonale sikkerhetskonferanse", "NATOs generalsekretær",
        "stortingsrepresentant", "Norges statsminister", "partileder i Arbeiderpartiet", "Norges energiminister",
        "statssekretær i Klima- og miljødepartementet",
    ]
    [rest] = texts(html, "ib-rad-full")
    assert rest == "vararepresentant til Stortinget (1989–1993) leder av Arbeidernes ungdomsfylking (1985–1989)"
    assert 'data-expandtext="og 2 til"' in html


def test_two_terms_share_one_heading_with_cabinet_and_full_dates():
    html = render({"P39": STOLTENBERG_P39})
    r = rows(html)
    i = [t for _, t in r].index("Norges statsminister")
    assert [t for _, t in r[i + 1:i + 9]] == [
        "17. oktober 2005 – 16. oktober 2013[r]",
        "Regjering Jens Stoltenbergs andre regjering",
        "Forgjenger Kjell Magne Bondevik",
        "Etterfølger Erna Solberg",
        "17. mars 2000 – 19. oktober 2001[r]",
        "Regjering Jens Stoltenbergs første regjering",
        "Forgjenger Kjell Magne Bondevik",
        "Etterfølger Kjell Magne Bondevik",
    ]


def test_back_to_back_terms_are_merged_but_a_different_role_is_not():
    html = render({"P39": STOLTENBERG_P39})
    periods = texts(html, "ib-verv-periode")
    assert "1. oktober 1993 – 30. september 2017[r]" in periods
    assert "22. november 1991 – 30. september 1993 (fast møtende vararepresentant)[r]" in periods
    assert texts(html, "ib-rad ib-rad--verv_wd_valgkr").count("Valgkrets Oslo valgdistrikt") == 2


def test_gap_between_terms_keeps_them_apart():
    html = render({"P39": [office("Q9045502", "2001-10-01", "2005-09-30", **MP),
                           office("Q9045502", "2009-10-01", "2013-09-30", **MP)]})
    assert texts(html, "ib-verv-periode") == ["1. oktober 2009 – 30. september 2013[r]",
                                              "1. oktober 2001 – 30. september 2005[r]"]


def test_merged_term_takes_successor_from_the_last_part():
    html = render({"P39": [office("Q9045502", "2001-10-01", "2005-09-30", P1365="Q209611"),
                           office("Q9045502", "2005-10-01", "2009-09-30", P1366="Q467948")]})
    assert texts(html, "ib-verv-periode") == ["1. oktober 2001 – 30. september 2009[r]"]
    assert "Forgjenger Thorbjørn Jagland" in texts(html, "ib-rad")
    assert "Etterfølger Jonas Gahr Støre" in texts(html, "ib-rad")


def test_open_and_coarse_periods():
    html = render({"P39": STOLTENBERG_P39})
    periods = texts(html, "ib-verv-periode")
    assert "fra 4. februar 2025[r]" in periods and "fra februar 2024[r]" in periods and "2002–2014[r]" in periods


def test_local_offices_still_replace_wikidata():
    html = render({"P39": STOLTENBERG_P39}, verv1="Ordfører", periode1="1990–1994")
    assert texts(html, "ib-verv-hode") == ["Ordfører"]


def test_maks_verv_is_configurable_in_the_schema():
    store = WikibaseStore(current_qid="Q1")
    env = ScribuntoEnv(store=store)
    person = env.lua.globals().require("Modul:Infoboks/felles/person")
    assert person.vervBlokker()["maksVerv"] == 8


# Other rows from the comparison ---------------------------------------------------------------------

def test_siblings_degree_year_and_membership_period():
    degree = st("P512", "wikibase-item", "Q22", qualifiers={"P585": sn("P585", "time", "1987", precision=9)})
    member = st("P463", "wikibase-item", "Q23", qualifiers={
        "P580": sn("P580", "time", "1973", precision=9), "P582": sn("P582", "time", "1994", precision=9)})
    html = render({"P3373": [st("P3373", "wikibase-item", "Q20"), st("P3373", "wikibase-item", "Q21")],
                   "P512": [degree], "P463": [member]}, schema="biografi")
    plain = dict((c.split("--")[-1], t) for c, t in rows(html) if "--" in c)
    assert plain["soesken"] == "Søsken Camilla Stoltenberg Nini Stoltenberg"
    assert plain["akademisk_grad"] == "Akademisk grad cand.oecon. (1987)"
    assert plain["medlem_av"] == "Medlem av Arbeidernes ungdomsfylking (1973–1994)"


@pytest.mark.parametrize("name,expected", [
    ("Jens Stoltenberg", "alt=Jens Stoltenbergs signatur"),
    ("Karl Marx", "alt=Karl Marx&#39; signatur"),
])
def test_signature_alt_text_names_the_person(name, expected):
    store = WikibaseStore(current_qid="Q1")
    store.add_entity("Q1", labels={"nb": name}, claims={
        "P31": [st("P31", "wikibase-item", "Q5")],
        "P109": [st("P109", "commons-media", "Signatur.svg")],
    })
    env = ScribuntoEnv(store=store)
    assert expected in env.invoke("Modul:Infoboks/motor", "vis", args={"1": "biografi"}, parent_args={})


def test_office_rows_are_marked_as_one_block_for_styling():
    html = render({"P39": STOLTENBERG_P39})
    classes = re.findall(r'<tr class="([^"]*)">', html)
    head = classes.index("ib-verv-hode")
    # Term line and detail rows below an office heading belong to the block; the heading itself does not.
    assert classes[head + 1].split() == ["ib-verv-periode", "ib-verv-del"]
    assert classes[head + 2].split()[-1] == "ib-verv-del"
    assert classes[-1].split() == ["ib-rad-full", "ib-verv-flere"]
    local = render({}, verv1="Ordfører", periode1="1990–1994", parti1="Høyre")
    assert re.findall(r'<tr class="([^"]*)">', local)[-2:] == ["ib-verv-periode ib-verv-del",
                                                                "ib-rad ib-rad--verv_parti1 ib-verv-del"]
