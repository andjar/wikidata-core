from harness.fixtures import make_statement as st, make_snak as sn
from harness.scribunto import ScribuntoEnv, WikibaseStore
from sports.kjor import HENDELSER, ROOT, miljo, tabellrader


def test_three_event_sample():
    env = miljo("stafett", ROOT / "wiki", False)
    edition, italy = "Q113553536", "Q140779254"
    env.store.add_entity(edition, claims={"P527": [st("P527", "wikibase-item", q) for q, _ in HENDELSER.values()]})
    env.store.entities[italy]["claims"]["P1344"] = [st("P1344", "wikibase-item", edition)]
    table = env.invoke("Modul:SportsResults/Medaljeoversikt", "main", args={1: edition})
    assert "Warholm" in table and "10,09" in table and "22,31" in table
    assert len(tabellrader(table)) == 4 and not env.warnings
    table = env.invoke("Modul:SportsResults/Medaljeliste", "main", parent_args={1: italy})
    assert "Fabbri" in table and "Weir" in table and "Warholm" not in table
    rows = tabellrader(env.invoke("Modul:Medaljer", "statistikk", args={1: edition}))
    assert sum(int(row[5]) for row in rows[1:]) == 9
    assert rows[3][2:6] == ["1", "0", "0", "1"] and "Norge" in rows[3][1]
    assert "Ingen medaljer" in env.invoke("Modul:Medaljer", "oversikt", args={1: edition, "class": "Q1"})


def test_ties_absent_medals_duplicated_rows_and_disqualification():
    store = WikibaseStore(current_qid="Q1")
    store.add_entity("Q1", claims={"P527": [st("P527", "wikibase-item", "Q2")] * 2})
    claims = []
    for i in range(3, 8):
        quals = {"P1352": sn("P1352", "quantity", "3"), "P1268": sn("P1268", "wikibase-item", f"Q1{i}")}
        if i != 5:
            quals["P166"] = sn("P166", "wikibase-item", "Q15889643")
        if i == 6:
            quals["P793"] = sn("P793", "wikibase-item", "Q1229261")
        if i == 7:
            del quals["P1268"]
        claims.append(st("P710", "wikibase-item", f"Q{i}", qualifiers=quals))
    store.add_entity("Q2", claims={"P710": claims * 2, "P2094": [st("P2094", "wikibase-item", "Q20")]})
    env = ScribuntoEnv(store=store)
    rows = tabellrader(env.invoke("Modul:Medaljer", "statistikk", args={"klasse": "Q20"}))
    assert len(rows) == 3 and [r[0] for r in rows[1:]] == ["1", "1"]
    assert rows[1][5] == "1" and "delegasjon" in env.warnings[0]
    out = env.invoke("Modul:Medaljer", "oversikt", args={"bruk_plassering": "ja"})
    assert "Q5" in out and "Q6" not in out and "Q7" in out
    assert "Ingen medaljer" in env.invoke("Modul:Medaljer", "oversikt", args={"kun_kildebelagt": "ja"})


def test_swimming_podium_does_not_guess_delegations():
    import json
    store = WikibaseStore(current_qid="Q1", entities=json.loads((ROOT / "tests/data/swimming.json").read_text()))
    store.add_entity("Q1", claims={"P527": [st("P527", "wikibase-item", "Q117156561")]})
    env = ScribuntoEnv(store=store)
    assert "Pan Zhanle" in env.invoke("Modul:Medaljer", "oversikt")
    assert "Ingen medaljer med entydig delegasjon" in env.invoke("Modul:Medaljer", "statistikk")
