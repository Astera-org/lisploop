"""Validation-only forecast of the head of each checked completion. CPU includes instrumentation."""
from argparse import ArgumentParser
import csv
import lzma
from pathlib import Path
import statistics


def read(path):
    p = Path(path)
    return p.open() if p.exists() else lzma.open(path + ".xz", "rt")


def ranks(rows):
    judged = [r for r in rows if int(r["checked"]) == 1 and int(r["heads"]) > 1 and r["order"] != "nil"]
    assert judged
    def fractional(key):
        return statistics.mean(float(r[key].replace("d", "e")) / (int(r["heads"])-1) for r in judged)
    return len(judged), round(fractional("order"), 4), round(fractional("rank"), 4)


def analyze(prefix, reference):
    print("Rank fraction is the share of alternative operations ahead of the winning head.")
    print("Base CPU includes shadow pricing but its cells and ordering are unchanged.")
    print("order scope arm checked wrong gained lost search judge fee setup test_count setup_cpu "
          "cpu priced_tasks original_rank priced_rank")
    for key in ("b1901", "b2919"):
        for view in ("active", "catalog", "archive"):
            name = f"{prefix}-{key}-{view}"
            with read(name + ".tsv") as f:
                data = list(csv.DictReader(f, delimiter="\t"))
            with read(name + ".log") as f:
                setup, cpu, count = map(int, f.read().split())
            arms = list(dict.fromkeys(r["arm"] for r in data))
            assert arms == ["base", "prior", "reverse"]
            for arm in arms:
                rows = [r for r in data if r["arm"] == arm]
                assert [int(r["id"]) for r in rows] == list(range(192))
                assert all(0 <= int(r["fee"]) < int(r["search"]) <= 1_000_000 for r in rows)
                if reference and arm == "base":
                    with read(f"{reference}-{key}-{view}-online.tsv") as f:
                        ref = list(csv.DictReader(f, delimiter="\t"))
                    assert len(rows) == len(ref)
                    for r, b in zip(rows, ref):
                        for col in ("id", "ops", "status", "checked", "search", "judge", "program"):
                            assert b[col] == r[col], (key, view, r["id"], col)
                codes = [int(r["checked"]) for r in rows]
                if arm == "base":
                    base = codes
                def cost(k):
                    return sum(int(r[k]) for r in rows)
                print(key, view, arm, codes.count(1), codes.count(-1),
                      sum(a != 1 and b == 1 for a, b in zip(base, codes)),
                      sum(a == 1 and b != 1 for a, b in zip(base, codes)),
                      cost("search"), cost("judge"), cost("fee"), setup if arm != "base" else 0,
                      count, round(cpu / 1e6, 3), round(cost("cpu-us") / 1e6, 3), *ranks(rows))


if __name__ == "__main__":
    cli = ArgumentParser(description=__doc__)
    cli.add_argument("prefix")
    cli.add_argument("--reference", help="Path through .../f2")
    args = cli.parse_args()
    analyze(args.prefix, args.reference)
