"""Verify and summarize paired runs of forest-run.lisp."""

import argparse
import csv
import lzma
from collections import Counter
from pathlib import Path

SCOPES = ("witness", "active", "catalog", "archive")


def read(src):
    with (src.open() if src.exists() else lzma.open(str(src) + ".xz", "rt")) as f:
        rows = list(csv.DictReader(f, delimiter="\t"))
    assert [int(r["id"]) for r in rows] == list(range(192))
    assert all((r["checked"] != "0") == (r["status"] == "fit") for r in rows)
    return rows


def show(prefix, modes, scopes):
    print("Comparison with rebuild (refine) across the same validation tasks. CPU in seconds.")
    print("order scope ops arm right wrong gained lost search judge cpu evaluated classes "
          "links visits split_calls split_cost statuses")
    for seed in ("b1901", "b2919"):
        for sc in scopes:
            group = {arm: read(Path(f"{prefix}-{seed}-{sc}-{arm}.tsv")) for arm in modes}
            ref = group["refine"]
            for name, data in group.items():
                assert all(r["arm"] == name and r["ops"] == ref[0]["ops"] for r in data)
                codes = Counter(int(r["checked"]) for r in data)
                statuses = dict(sorted(Counter(r["status"] for r in data).items()))
                def cost(k):
                    return sum(int(r[k]) for r in data)
                won = lost = 0
                for a, b in zip(ref, data):
                    won += a["checked"] != "1" and b["checked"] == "1"
                    lost += a["checked"] == "1" and b["checked"] != "1"
                    if a["status"] == b["status"] == "fit":
                        assert a["size"] == b["size"], (name, a, b)
                    if b["status"] == "miss":
                        assert a["status"] != "fit", (name, a, b)
                    if a["status"] == "miss":
                        assert b["status"] != "fit", (name, a, b)
                print(seed, sc, ref[0]["ops"], name, codes[1], codes[-1], won, lost,
                      cost("search"), cost("judge"), f'{cost("cpu-us") / 1e6:.2f}',
                      *(cost(k) for k in ("candidates", "classes", "links", "visits", "calls", "split")),
                      statuses)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("prefix")
    parser.add_argument("--modes", nargs="+", default=["dense", "refine", "forest"])
    parser.add_argument("--scopes", nargs="+", default=SCOPES)
    args = parser.parse_args()
    show(args.prefix, args.modes, args.scopes)
