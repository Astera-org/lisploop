"""Verify and compare ordinary, type-indexed and shuffled dictionary admission records."""
import argparse
from collections import Counter
import lzma
from pathlib import Path
import re

ORDERS = {"gradedRepair": (1877, 6217), "repair1": (4195, 6329, 7816, 4099, 7117, 8461)}


def properties(line):
    # The logs contain no strings or reader macros. Keep a nested object
    # as a tuple including dots in verdict pairs, and require one record per line.
    assert not re.search(r'[;"#]', line)
    levels = [[]]
    for item in re.findall(r"\(|\)|[^\s()]+", line):
        if item == "(":
            levels.append([])
        elif item == ")":
            nested = levels.pop()
            levels[-1].append(tuple(nested))
        else:
            levels[-1].append(() if item == "nil" else int(item) if item.isdecimal() else item)
    assert len(levels) == len(levels[0]) == 1
    return record(levels[0][0])


def record(values):
    assert len(values) % 2 == 0
    return dict(zip(values[::2], values[1::2]))


def load(name):
    p = Path(name + ".sexp")
    with (p.open() if p.exists() else lzma.open(str(p)+".xz", "rt")) as f:
        return [properties(line) for line in f]


def stream(events):
    trials, final = events[-193:-1], events[-1]
    assert [row[":id"] for row in trials] == list(range(61, 253))
    assert all(0 <= r[":work"] <= 5_000_000 for r in trials)
    report = record(final[":stream"])
    assert report[":search"] == sum(r[":work"] for r in trials)
    verdicts = [r[":result"] for r in trials]
    assert verdicts.count(":checked") == report[":right"]
    assert verdicts.count(":wrong") == report[":wrong"]
    return verdicts, report[":search"], final[":work"]


def compare(path, base, seed):
    ref = load(f"{base}-{seed}-all")
    assert ref[0][":seed"] == seed
    verdict, search, cost = stream(ref)
    details = record(ref[1][":start"])
    enrolled = record(ref[2][":finish"])[":admitted"]
    print(seed, "all", len(enrolled), len(enrolled), ref[3][":vetting"], ref[4][":work"],
          verdict.count(":checked"), verdict.count(":wrong"), 0, 0, search, cost)
    sizes = {}
    for kind in ("typed", "permute"):
        data = load(f"{path}-{seed}-{kind}")
        start, finished = data[0], data[-194]
        assert start[":seed"] == seed and start[":mode"] == ":"+kind
        assert start[":proposed"] == details[":proposed"]
        assert len(start[":labels"]) == 64 and len(finished[":stream"]) == 192
        assert [r[":group"] for r in data[-193:-1]] == list(finished[":stream"])
        group, marks = Counter(start[":labels"]), Counter(finished[":stream"])
        assert sizes.setdefault("panel", group) == group
        assert sizes.setdefault("stream", marks) == marks
        assert finished[":groups"] == len(group)
        assert len(data) == 195 + 3 * len(group)
        scopes, charged, verified = {}, 0, 0
        for j in range(1, 1 + 3 * len(group), 3):
            cls, outcome, test = data[j:j+3]
            key = cls[":group"]
            assert group[key] == cls[":cases"] == len(test[":verdicts"]) and key not in scopes
            end = record(outcome[":finish"])
            assert test[":recheck"] == ":both" and set(end[":admitted"]) == set(end[":active"])
            assert test[":admitted"] == len(end[":active"])
            charged += outcome[":work"]
            verified += test[":work"]
            scopes[key] = set(end[":active"])
        assert charged == finished[":vetting"]
        response, effort, total = stream(data)
        gains = sum(a != ":checked" == b for a, b in zip(verdict, response))
        losses = sum(a == ":checked" != b for a, b in zip(verdict, response))
        print(seed, kind, len(set.union(*scopes.values())),
              round(sum(marks[k] * len(names) for k, names in scopes.items()) / 192, 1),
              charged, verified, response.count(":checked"), response.count(":wrong"),
              gains, losses, effort, total)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("prefix")
    parser.add_argument("base", help="Prefix of the unconditional runs, ending in gradedRepair or repair1")
    args = parser.parse_args()
    print("Gains and losses relative to unconditional joint admission.")
    print("order guard active average_per_task vetting recheck checked wrong gain loss search paid")
    for seed in ORDERS[Path(args.base).name]:
        compare(args.prefix, args.base, seed)


if __name__ == "__main__":
    main()
