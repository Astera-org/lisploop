"""Frozen frontier diagnostics from unresolved.lisp. No within-panel training."""
from argparse import ArgumentParser
from collections import Counter
import csv
import lzma
from pathlib import Path


def read(name):
    path = Path(name)
    return path.open() if path.exists() else lzma.open(name + ".xz", "rt")


def report(prefix, arms, n, budget):
    print("Gains and losses measured against the active deployment and packed archive exploration.")
    print("order arm checked bad_wide failed_admission unique +active -active +archive -archive search oracle "
          "attempt paid setup judge cpu wall successes_by_route")
    for k in ("b1901", "b2919", "t1901", "t2919"):
        targets = None
        data, passes, fees = {}, {}, {}
        for arm in arms:
            filename = f"{prefix}-{k}-{arm}"
            with read(filename + ".tsv") as f:
                rows = list(csv.DictReader(f, delimiter="\t"))
            with read(filename + ".log") as f:
                line = f.read().strip()
                fees[arm] = int(line.split()[0]) if line else 0
            assert (fees[arm] == 0) == (arm in ("archive", "rebuild", "active", "activepacked", "plain"))
            assert len(rows) == len({int(r["id"]) for r in rows}) == n
            ids = [(r["id"], r["given"]) for r in rows]
            if targets is None:
                targets = ids
            assert targets == ids
            for r in rows:
                assert int(r["search"]) + int(r["oracle"]) <= int(r["attempt"]) <= budget
                assert int(r["attempt"]) <= int(r["paid"])
                assert (r["status"] in {"consistent", "failed-check"}) == (r["wide"] in {"checked", "wrong"})
                assert arm == r["arm"]
            data[arm] = rows
            passes[arm] = {r["id"] for r in rows if r["status"] == "consistent" and r["wide"] == "checked"}
        for arm, rows in data.items():
            ok = passes[arm]
            fail = sum(r["status"] == "failed-check" for r in rows)
            wrong = sum(r["status"] == "consistent" and r["wide"] == "wrong" for r in rows)
            others = set().union(*(v for a, v in passes.items() if arm != a))
            def cost(k):
                return sum(int(r[k]) for r in rows)
            active, arch = passes["active"], passes["archive"]
            print(k, arm, len(ok), wrong, fail, len(ok - others), len(ok - active), len(active - ok),
                  len(ok - arch), len(arch - ok), cost("search"), cost("oracle"), cost("attempt"),
                  cost("paid"), fees[arm], cost("judge"), round(cost("cpu-us")/1e6, 3),
                  round(cost("wall-us")/1e6, 3), dict(Counter(r["winner"] for r in rows if r["id"] in ok)))


if __name__ == "__main__":
    cli = ArgumentParser(description=__doc__)
    cli.add_argument("prefix")
    cli.add_argument("--arms", nargs="+", default=["active", "rebuild", "archive", "used", "roots"])
    cli.add_argument("--count", type=int, default=96)
    cli.add_argument("--budget", type=int, default=20_000_000)
    args = cli.parse_args()
    report(args.prefix, args.arms, args.count, args.budget)
