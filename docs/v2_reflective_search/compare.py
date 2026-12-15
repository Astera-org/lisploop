"""Per-task transition reports. X4 files use the public verdict vocabulary."""
from collections import Counter
from pathlib import Path
import argparse

def read(path):
    rows = {}
    for line in path.read_text().splitlines():
        words = line.split(" | ", 1)[0].split()
        if words[2] == "held-out":
            assert words[0] not in rows
            rows[words[0]] = (words[3], int(words[4]), line.split("|")[-1].strip())
    return rows


def compare(a, b):
    l, r = read(a), read(b)
    assert l and l.keys() == r.keys()
    both = [k for k in l if l[k][0] == r[k][0] == "sound"]
    print(f"{a.name} to {b.name} on {len(l)}")
    print(Counter((l[k][0], r[k][0]) for k in l))
    for group, keys in [("all", l), ("common sound", both)]:
        if keys:
            w, v = (sum(rows[k][1] for k in keys) for rows in (l, r))
            print(f"  {group} {len(keys)} tasks, {w} -> {v} cells, {100*(1-v/w):.2f}% saved")
    for k in l:
        if l[k][0] != r[k][0]:
            print(k, *l[k], "->", *r[k])


if __name__ == "__main__":
    cli = argparse.ArgumentParser()
    cli.add_argument("paths", type=Path, nargs="*")
    args = cli.parse_args()
    if args.paths:
        compare(*args.paths)
    else:
        here = Path(__file__).resolve().parent
        base = here.parent / "v2_integration_audit" / "results"
        for arm in ["early", "wake"]:
            compare(base / f"x4-{arm}-tasks.txt", here / "results" / f"x4-{arm}.txt")
        for name in ["x4", "lifted"]:
            for left, right in [("early", "wake"), ("wake", "projected")]:
                compare(*(here / "results" / f"{name}-{arm}.txt" for arm in (left, right)))
