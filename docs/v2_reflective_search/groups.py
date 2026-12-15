"""Check first-campaign admissions and 192 paired, oracle-free training outcomes."""

import argparse
from collections import Counter
from pathlib import Path
import runpy

HERE = Path(__file__).resolve().parent
PARSER = runpy.run_path(str(HERE / "partition.py"))
record, stream = (PARSER[k] for k in ("record", "stream"))
RUNS = [("gradedGroups", "gradedRepair", (1877, 6217)), ("groups", "repair1", (4195, 6329, 7816, 4099, 7117, 8461))]
BASE = HERE / "results/x5"


def load(path):
    return PARSER["load"](str(path))


def tally(events, order):
    assert events[0][":seed"] == order and len(events) == 198
    init = record(events[1][":start"])
    finish = record(events[2][":finish"])
    tx, review = events[3:5]
    assert init[":channel"] == finish[":channel"] == review[":recheck"]
    active = finish[":active"]
    assert sorted(active) == sorted(finish[":admitted"])
    assert set(active) <= set(init[":proposed"]) and len(active) == review[":admitted"]
    check = record(finish[":after"])
    trials = review[":verdicts"]
    assert len(trials) == 64 and sum(v[2] for v in trials) == check[":search"]
    assert sum(v[0] == ":checked" for v in trials) == check[":right"]
    assert sum(v[0] == ":wrong" for v in trials) == check[":wrong"]
    assert sum(c for _, _, c in tx[":transactions"]) == tx[":work"]
    verdicts, search, paid = stream(events)
    return dict(start=init, sets=init.get(":groups", ()), active=len(active), panel=check[":right"],
                trials=tx[":trials"], vetting=tx[":vetting"], training=tx[":work"],
                recheck=review[":work"], right=verdicts.count(":checked"), wrong=verdicts.count(":wrong"),
                search=search, paid=paid, verdicts=verdicts)


def count(rows):
    return Counter(name for group in rows for name in group)


def report(folder):
    print("Gains and losses on 192 problems relative to the earlier joint removal sweep")
    print("order scope method groups active validation_checked trials vetting training recheck "
          "right wrong gain loss search total_paid")
    for tag, baseline, orders in RUNS:
        for n in orders:
            old = tally(load(BASE / f"{baseline}-{n}-all"), n)
            def entry(data, scope, kind):
                gains = sum(a != ":checked" and b == ":checked"
                            for a, b in zip(old["verdicts"], data["verdicts"]))
                losses = gains - data["right"] + old["right"]
                print(n, scope, kind, len(data["sets"]),
                      *(data[x] for x in ("active", "panel", "trials", "vetting", "training", "recheck",
                                           "right", "wrong")), gains, losses, data["search"], data["paid"])
            entry(old, "joint", "sweep")
            if n in (4195, 6329, 7816):
                entry(tally(load(BASE / f"nm4-joint-{n}-used"), n), "joint", "union")
            for scope in ("bank", "joint"):
                for kind in ("same", "one", "shuffle"):
                    data = tally(load(folder / f"{tag}-{n}-{scope}-{kind}"), n)
                    assert data["start"][":channel"] == (":both" if scope == "joint" else ":witness")
                    assert data["start"][":initial"] == old["start"][":initial"]
                    if scope == "joint":
                        assert data["start"][":joint"] == old["start"][":joint"]
                    if kind == "same":
                        groups = data["sets"]
                        joint = data["start"][":joint"]
                    assert joint == data["start"][":joint"] and count(groups) == count(data["sets"])
                    if kind == "one":
                        assert all(len(g) == 1 for g in data["sets"])
                    else:
                        assert list(map(len, groups)) == list(map(len, data["sets"]))
                    entry(data, scope, kind)


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("folder", type=Path)
    report(cli.parse_args().folder)
