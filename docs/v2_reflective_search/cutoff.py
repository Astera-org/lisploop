"""Unconditional stopping times from the two recorded time-to-outcome vectors."""

from pathlib import Path
import csv
import sys
import lzma


def measured(file):
    with (Path(file).open() if Path(file).exists() else lzma.open(file + ".xz", "rt")) as f:
        return [(int(r["checked"]), int(r["search"])) for r in csv.DictReader(f, delimiter="\t")]


def estimated(left, right, at, budget):
    for (x, cost), (y, other) in zip(left, right):
        if cost <= at and x != 0:
            yield x, cost
        else:
            total = min(cost, at) + other
            yield (y, total) if total <= budget else (0, budget)


def summary(pairs):
    return sum(k == 1 for k, _ in pairs), sum(k == -1 for k, _ in pairs), sum(c for _, c in pairs)


def fit(left, right, budget):
    winner = None
    for at in sorted({0, *(cost for k, cost in left if k == 1)}):
        if at > budget:
            continue
        outcomes = list(estimated(left, right, at, budget))
        if any(a < b for (a, _), (b, _) in zip(outcomes, right)):
            continue
        diff = sum(a - b for (a, _), (b, _) in zip(outcomes, right))
        common = sum(y - x for (a, x), (b, y) in zip(outcomes, right) if a == b == 1)
        rank = diff, common, -at
        if winner is None or rank > winner[0]:
            winner = (rank, at, summary(right), summary(outcomes))
    return winner


if __name__ == "__main__":
    for seed in ("b1901", "b2919"):
        cold = measured(f"{sys.argv[1]}-{seed}-cold-refine.tsv")
        for scope in ("deployed", "both", "only", "archive", "catalog"):
            whole = measured(f"{sys.argv[1]}-{seed}-{scope}-online.tsv")
            assert len(whole) == len(cold) == 192
            for direction, x, y in (("cold-first", cold, whole), ("cold-last", whole, cold)):
                print(seed, scope, direction, fit(x, y, 5_000_000))
