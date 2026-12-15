"""Probe ranking heuristics for a support containing several possible keys.
Numpy is used only by this offline inspection of development columns."""
import argparse
from collections import defaultdict
import csv
from itertools import product
import lzma
from pathlib import Path
import sys

import numpy as np


def read(path):
    tasks = defaultdict(lambda: defaultdict(list))
    with (path.open() if path.exists() else lzma.open(str(path)+".xz", "rt")) as f:
        for r in csv.DictReader(f, delimiter="\t"):
            task = (r["CODING"], int(r["DEPTH"]), int(r["SEED"]))
            tasks[task][r["KIND"]].append(np.fromstring(r["VALUES"], sep=",", dtype=np.int64))
    return tasks


def paired(v):
    return v * (v - 1)


def scores(y, keys, guards):
    """Every array is observed. There are no truth columns in this call."""
    n = len(y)
    labels, y = np.unique(y, return_inverse=True)
    size = len(labels)
    left = guards.sum(axis=1)
    right = n-left

    def counts(codes, width):
        return np.array([np.bincount(codes, weights=mask, minlength=width) for mask in guards])

    hist = np.bincount(y)
    yc = counts(y, size)
    y1 = paired(yc).sum(axis=1) / (left-1)
    y2 = paired(hist-yc).sum(axis=1) / (right-1)
    answer = {"order": np.zeros(len(left)), "balance": np.minimum(left, right), "purity": y1+y2}
    first, second, stable, supported = [], [], [], []
    for column in keys:
        alphabet, col = np.unique(column, return_inverse=True)
        width = len(alphabet)
        if width < 2 or width * 2 > n:
            continue
        joint = y + size * col
        both = np.bincount(joint, minlength=width*size).reshape(width, size)
        one = counts(joint, width*size).reshape(-1, width, size)
        other = both - one

        def quality(part):
            mass = part.sum(axis=2)
            good = paired(part).sum(axis=2)
            # A singleton has no repeated observation from which to predict.
            return (good / np.maximum(1, mass-1)).sum(axis=1)

        a, b = quality(one), quality(other)
        first.append(a)
        second.append(b)
        # Total variation of the marginals measures loss of key support.
        p = one.sum(axis=2) / left[:, None]
        q = other.sum(axis=2) / right[:, None]
        stable.append(np.minimum(p, q).sum(axis=1))
        supported.append(((one != 1)*one + (other != 1)*other).sum(axis=(1, 2)))
    first, second, stable = map(np.array, (first, second, stable))
    for name, weights in (("key", 1.), ("stable", stable)):
        answer[name] = (first*weights).max(axis=0) + (second*weights).max(axis=0)
        gain = ((first-y1)*weights).max(axis=0) + ((second-y2)*weights).max(axis=0)
        answer[name+"-gain"] = gain
        answer[name+"-contrast"] = np.abs((first/left - second/right)*weights).max(axis=0)
    answer["partners"] = np.sum(supported, axis=0)
    return answer


def probe(task):
    goal, = task["TARGET"]
    keys, tests, truth = [np.stack(task[k]) for k in ("KEY", "GUARD", "GENERATOR")]
    for j in range(-1, len(truth)):
        if j != -1 and len(truth) == 2:
            continue
        for side in ([0, 1] if j != -1 else [0]):
            use = truth[j] == side if j >= 0 else np.ones(len(goal), dtype=bool)
            subset = tests[:, use]
            n = subset.sum(axis=1)
            ok = (n >= 4) & (n <= use.sum()-4)
            active = subset[ok]
            # Neither the scorer nor the generator order the candidate list.
            proposals = scores(goal[use], keys[:, use], active)
            known = truth[:, use]
            good = ((active[:, None] == known).all(axis=-1) | (active[:, None] != known).all(axis=-1)).any(axis=-1)
            assert good.any()
            for label, score in proposals.items():
                perm = np.argsort(-np.round(score, 10), kind="stable")
                rank = np.flatnonzero(good[perm])[0]
                yield [j, side, len(perm), label, int(rank)+1]


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("columns", type=Path)
    args = parser.parse_args()
    out = csv.writer(sys.stdout, delimiter="\t", lineterminator="\n")
    out.writerow("coding depth seed cut side guards method first".split())
    for k, task in read(args.columns).items():
        for item in probe(task):
            out.writerow([*k, *item])
