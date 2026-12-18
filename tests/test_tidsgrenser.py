"""Check the interval rules against all possible pairs of actual dates."""
from datetime import date
from itertools import combinations_with_replacement, product

from harness.fixtures import make_snak, make_statement
from harness.scribunto import ScribuntoEnv


def test_partial_dates_against_calendar():
    env = ScribuntoEnv()
    time = env.lua.globals().require("Modul:WikidataKjerne/tidsutvalg")
    days = ["2020-12-31", "2021-01-01", "2021-08-01", "2021-08-15",
            "2021-08-31", "2021-09-01", "2021-12-31", "2022-01-01"]

    def possible_days(value):
        if len(value) == 10:
            return [value]
        first = date.fromisoformat(value + ("-01" if len(value) == 7 else "-01-01"))
        return [date.fromordinal(first.toordinal() + i).isoformat()
                for i in range(31 if len(value) == 7 else 365)]

    windows = []
    for start, end in combinations_with_replacement(days, 2):
        for rule in ["overlapper", "i_periode", "på_dato"]:
            if rule == "på_dato" and start != end:
                continue
            args = dict(dato=start) if rule == "på_dato" else dict(fra=start, til=end)
            windows.append((rule, start, end, time.les(rule, env.to_lua(args))))

    for a, b in product(days + ["2021-08", "2021"], repeat=2):
        q = {pid: make_snak(pid, "time", value, precision={4: 9, 7: 10, 10: 11}[len(value)])
             for pid, value in [("P580", a), ("P582", b)]}
        statement = env.to_lua(make_statement("P39", "wikibase-item", "Q1", qualifiers=q))
        pairs = [(s, e) for s, e in product(possible_days(a), possible_days(b)) if s <= e]
        for rule, start, end, window in windows:
            if rule == "overlapper":
                results = {s <= end and e >= start for s, e in pairs}
            else:
                results = {s <= start and e >= end for s, e in pairs}
            # Empty (impossible dates) and mixed (uncertain) both need a warning.
            expected = results.pop() if len(results) == 1 else None
            assert time.passer(statement, window) is expected, (a, b, rule, start, end)
