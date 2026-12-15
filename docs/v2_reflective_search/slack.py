"""Compare slack pricing, the ordinary bank and joint expansion."""

import argparse
import csv
import lzma
from fractions import Fraction
from pathlib import Path
import runpy

READ = runpy.run_path(str(Path(__file__).with_name("partition.py")))
CASES = {"gradedSlack": (1877, 6217), "slack": (4195, 6329, 7816, 4099, 7117, 8461)}
RANK = dict(wrong=-1, miss=0, checked=1)


def delta(rows, base):
    return [RANK[u["status"]] - RANK[v["status"]] for u, v in zip(rows, base)]


def examine(path, seed):
    with (path.open() if path.exists() else lzma.open(str(path)+".xz", "rt")) as f:
        data = list(csv.DictReader(f, delimiter="\t"))
    assert len(data) == 512
    for cap in (1000000, 5000000):
        for mode in ("base", "joint", "bank", "slack"):
            rows = [r for r in data if r["mode"] == mode and int(r["budget"]) == cap]
            assert list(range(64)) == [int(r["id"]) for r in rows]
            assert len({(r["share"], r["paid"], r["win"]) for r in rows}) == 1
            assert all(0 <= int(r["work"]) <= cap for r in rows)
            work = sum(int(r["work"]) for r in rows)
            if mode == "base":
                base, old = rows, work
                free = 1 - Fraction(max((int(r["work"]) for r in rows if r["status"] == "checked"), default=0), cap)
            if mode == "bank" and cap == 1000000:
                programs = READ["load"](str(path.parent / f"examine-{seed}"))
                checked = {v[":id"]: v for v in programs}
                assert len(checked) == len(programs)
                for i, row in enumerate(rows):
                    if row["status"] == "miss":
                        assert i not in checked
                    else:
                        p = checked[i]
                        assert p[":status"] == ":" + row["status"] and p[":work"] == int(row["work"])
            change = delta(rows, base)
            win = rows[0]["win"]
            common = sum(int(v["work"]) - int(u["work"]) for u, v in zip(rows, base)
                         if u["status"] == v["status"] == "checked")
            better = min(change) >= 0 and (max(change) > 0 or work < old and common > 0)
            assert (win == "1") == better
            assert Fraction(rows[0]["share"]) == min(Fraction(1, 4), free if mode == "slack" else 1)
            print(seed, cap, mode, rows[0]["share"], sum(r["status"] == "checked" for r in rows),
                  sum(r["status"] == "wrong" for r in rows),
                  sum(v["status"] == "checked" and u["status"] != "checked" for u, v in zip(rows, base)),
                  sum(v["status"] != "wrong" and u["status"] == "wrong" for u, v in zip(rows, base)),
                  work, rows[0]["paid"], win)
    return [(seed, p[":name"], p[":id"], p[":route"], p[":program"])
            for p in programs if p[":status"] == ":wrong"]


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("folder", type=Path)
    root = cli.parse_args().folder
    failed = []
    print("order cap mode share checked wrong lost_success new_wrong search paid accepted")
    for tag, orders in CASES.items():
        for n in orders:
            failed.extend(examine(root / f"{tag}-{n}.tsv", n))
    print("Errors on the 1M module panel, packed only")
    for row in failed:
        print(*row)
