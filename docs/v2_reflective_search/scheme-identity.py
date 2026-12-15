"""Check allocation changes via the source and ordinal at this signature.

Check the complete ordered set of specializations on both sides. A raw
spelling change alone is immaterial. Do not identify distinct occurrences
or source definitions, even if they have the same type or support.
"""
from collections import Counter
from pathlib import Path
import argparse
import lzma
import re
import runpy

api = runpy.run_path(str(Path(__file__).with_name("scheme-summary.py")))


def signature(r):
    x = r["input"][1:-1]
    tokens = re.findall(r"\((?:[^()]|\([^()]*\))*\)|:[a-z]+", x)
    assert " ".join(tokens) == x
    args = " ".join(f"(seq {t})" for t in tokens)
    return f"(fn ({args}) (seq {r['output']}))".replace(":", "")


def names(path):
    setup, maps = {}, {}
    with lzma.open(path / "setup.txt.xz", "rt") as f:
        for line in f:
            fields = line.rstrip("\n").split("\t")
            if "specialize" not in fields:
                continue
            *arm, sig, _, raw = fields
            assert arm.pop() == "specialize"
            if len(arm) == 4:
                control, mode, q, ground = arm
                assert q == "plain"
            else:
                mode, control, ground = arm
            key = mode, control, ground, sig
            assert key not in setup
            setup[key] = []
            maps[key] = {}
            for token in filter(bool, raw.split(",")):
                assigned, _, source = token.partition("=")
                origin = source or assigned.split("-")[0]
                assert re.fullmatch(r"(hof_|g)[0-9]+", origin)
                assert assigned not in maps[key]
                maps[key][assigned] = f"{origin}#{setup[key].count(origin)}"
                setup[key].append(origin)
    return setup, maps


def translate(row, table):
    key = row["mode"], row["control"], row["ground"], signature(row)
    lookup = table[key]
    assert int(row["names"]) == len(lookup)
    return re.sub(r"(?<=\()(?:specialized_\d+|hof_\d+-\d+|g\d+)(?= )",
                  lambda m: lookup[m[0]], row["program"])


def compare(left, right):
    a, at = names(left)
    b, bt = names(right)
    print("activations", len(a), len(b))
    diffs = [k for k in a if a[k] != b.get(k)]
    for key in diffs[:4]:
        print("scope delta", key, a[key], b.get(key))
    print("changed scopes", len(diffs))
    old = api["comparable"](left)
    new = api["comparable"](right)
    assert len(old) == len(new) and old
    counters, costs = Counter(), Counter()
    for x, y in zip(old, new, strict=True):
        assert x.keys() == y.keys() and all(x[k] == y[k] for k in
            ("mode", "control", "ground", "id", "group", "name", "input", "output"))
        counters.update(k for k in x if x[k] != y[k])
        if translate(x, at) != translate(y, bt):
            counters["program by source"] += 1
        for k in ("charged", "judge", "setup"):
            costs[k] += int(y[k]) - int(x[k])
    print(len(old), "runs, differences by field", counters)
    print("Additional work", dict(costs))
    assert a == b


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("left", type=Path)
    p.add_argument("right", type=Path)
    args = p.parse_args()
    compare(args.left, args.right)
