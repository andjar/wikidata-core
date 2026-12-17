"""New tables from plain definitions, on real Wikidata (tests/data/oslo_stoltenberg.json, 17.12.2026).

The snapshot was made with tools/hent_wikidata_utdrag.js:
    hentUtdrag({ egenskaper: { Q57665: ['P39'], Q585: ['P1082', 'P6'] }, folg: { P6: ['P569', 'P570', 'P102'] } })
"""

from __future__ import annotations

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "sports"))

from harness.scribunto import ScribuntoEnv  # noqa: E402
from harness.wikidata_utdrag import load_utdrag  # noqa: E402
from kjor import mal_stub, tabellrader  # noqa: E402

DATA = ROOT / "tests" / "data" / "oslo_stoltenberg.json"


def _vis(defn: str, qid: str):
    env = ScribuntoEnv(store=load_utdrag(DATA, current_qid=qid), wiki_dir=ROOT / "wiki", page_title="Test",
                       template_expander=mal_stub)
    out = env.invoke("Modul:Tabell/motor", "vis", args={"1": defn}, parent_args={})
    return out, tabellrader(out), env


def test_verv_nyeste_forst_med_kilder():
    out, rader, env = _vis("verv", "Q57665")
    assert rader[0] == ["Verv", "Fra", "Til", "For", "Forgjenger", "Etterfølger", "Kilde"]
    assert len(rader) == 1 + 18
    assert rader[1][:2] == ["[[Norges finansminister]]", "4. februar 2025"]
    assert rader[-1][1] == "1985"                          # year precision, oldest last
    statsminister = [r for r in rader if r[0] == "[[Norges statsminister]]"]
    assert statsminister[0][4:6] == ["[[Kjell Magne Bondevik]]", "[[Erna Solberg]]"]
    assert out.count("UNIQ--ref") == 16                    # 2 statements have no references
    assert env.warnings == []
    assert not any(a == "X" for _, a in env.store.entity_usage)


def test_befolkning_eldste_forst_uten_delomraader():
    out, rader, env = _vis("befolkning", "Q585")
    assert [r[:2] for r in rader[1:]] == [
        ["1. januar 2013", "623 966"], ["2018", "673 469"], ["1. januar 2019", "681 071"],
        ["1. januar 2020", "693 494"], ["1. januar 2023", "709 037"], ["1. januar 2024", "717 710"],
    ]  # (tabellrader collapses the no-break space) the 31.03.2023 figure applies to part of Oslo (P518) and is left out
    assert env.warnings == []


def test_sorterbare_kolonner_har_sorteringsnokkel():
    out, _, _ = _vis("befolkning", "Q585")
    assert '<td data-sort-value="120130101">1. januar 2013</td>' in out   # numeric date key, not the text
    assert out.count('data-sort-value=') == 12             # date and number in each of 6 rows
    assert '<th scope="col">Tidspunkt</th>' in out
