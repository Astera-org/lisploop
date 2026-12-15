"""Compare semantic fingerprints after renaming the two input positions.

Read held-out task recipes strictly OFFLINE. This is a data integrity and
sensitivity check. Only the generated I/O samples enter the kernel.
"""

import argparse
from collections import Counter, defaultdict
import csv
from hashlib import sha256
import json
from pathlib import Path
import random
import runpy

REPO = Path(__file__).resolve().parents[2]
gen = runpy.run_path(str(REPO / "v2/gates/make-x5-tasks.py"))
seq = gen["seq"]


def fingerprints(term, frames):
    return {seq.eval_term(term, env) for env in frames}


def index(folder):
    data = json.loads((folder / "index.json").read_text())
    renamed = [(name, entry) for name, entry in data.items() if name.startswith("shift-")]
    assert len(renamed) == 240
    for name, entry in renamed:
        assert data[name.replace("shift-", "transfer-")] == entry
    return {key: gen["parse_expression"](row["expression"]) for key, row in data.items()
            if not key.startswith("shift-")}


def cases(frames, prior):
    ref = index(prior / "x5")
    table = defaultdict(set)
    orig = defaultdict(set)
    for group, term in gen["earlier_examples"](prior):
        table[group] |= fingerprints(term, frames)
        orig[group].add(seq.eval_term(term, frames[0]))
    print("Number of distinct outcomes in the fixed frame, and after allowing either input order")
    for group in sorted(table):
        print(group, len(orig[group]), len(table[group]))
    controls = {k: v for k, v in ref.items() if k.startswith("transfer-")}
    assert len(controls) == 240
    lost = defaultdict(set)
    train = ("validation", "stream", "single")
    for key, term in controls.items():
        values = fingerprints(term, frames)
        for group in train + ("x4",):
            if table[group] & values:
                lost[group].add(key)
        assert seq.eval_term(term, frames[0]) not in orig["stream"] | orig["validation"]
    print("Original test recipes matching at least one problem in each partition up to exchange")
    for group in train + ("x4",):
        print(group, len(lost[group]))
    exclude = set.union(*(lost[group] for group in train))
    clean = set(controls) - exclude
    print("Disjoint from training, validation and one-step recipes", len(clean), "out of", len(controls))
    print("Disjoint also from the earlier X4 battery", len(clean - lost["x4"]))
    print("Excluded from the first sensitivity analysis", " ".join(sorted(exclude)))
    return clean, clean - lost["x4"], set().union(*table.values())


def check(folder, frames, occupied, staged=False):
    data = index(folder)
    counts = Counter()
    seen = set()
    for k, term in data.items():
        values = fingerprints(term, frames)
        assert not (values & occupied or values & seen), k
        seen.update(values)
        counts[k.split("-")[0]] += 1
    assert counts == dict(transfer=240, validation=192, stream=384 if staged else 2000)
    if staged:
        for prefix in counts:
            depths = Counter(gen["depth"](term) for key, term in data.items()
                             if key.startswith(prefix + "-"))
            assert depths == {d: counts[prefix] // 2 for d in
                              ((5, 6) if prefix == "transfer" else (2, 3))}
            print("Curriculum", prefix, sorted(depths.items()))
    print("Independent expressions with no exact or exchanged overlap", len(data))
    print("Curriculum checksum list" if staged else "Replica checksum list",
          sha256((folder / "SHA256SUMS").read_bytes()).hexdigest())
    return occupied | seen


def arm(score, mode, included):
    with (score / mode / "tasks.tsv").open() as f:
        rows = list(csv.DictReader(f, delimiter="\t"))
    assert len(rows) == len({r["task"] for r in rows}) == 480
    data = {r["task"]: r for r in rows if r["task"].replace("shift-", "transfer-") in included}
    assert len(data) == 2 * len(included)
    return data


def cost(arm, ids):
    return sum(int(arm[k]["search"]) + int(arm[k]["verification"]) for k in ids)


def sample(score, name, keys):
    ref = arm(score, "cold", keys)
    for mode in ("cold", "library", "full"):
        trial = arm(score, mode, keys)
        assert ref.keys() == trial.keys()
        win = {k for k in ref if ref[k]["verdict"] == "checked"}
        new = {k for k in trial if trial[k]["verdict"] == "checked"}
        common = win & new
        print(score.parent.parent.name, score.name, name, mode, len(trial), len(new),
              sum(r["verdict"] == "wrong" for r in trial.values()), len(new-win), len(win-new),
              cost(trial, trial), cost(ref, ref)-cost(trial, trial), len(common),
              cost(ref, common), cost(trial, common))


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("replica", type=Path)
    cli.add_argument("score", type=Path, nargs="*")
    cli.add_argument("--tasks", type=Path, default=REPO / "v2/gates/results/tasks")
    cli.add_argument("--curriculum", type=Path)
    options = cli.parse_args()
    inputs = seq.make_inputs(random.Random(20261212), ["xs", "ys"], rows=64, lo_len=0, hi_len=9)
    frame = (inputs, gen["exchange"](inputs))
    clean, historical, used = cases(frame, options.tasks)
    all_used = check(options.replica, frame, used)
    if options.curriculum:
        check(options.curriculum, frame, all_used, staged=True)
    if options.score:
        print("order hour sensitivity method n checked wrong gained lost paid saved "
              "common cold_on_common method_on_common")
        for s in options.score:
            sample(s, "novel", clean)
            sample(s, "novel+x4", historical)
