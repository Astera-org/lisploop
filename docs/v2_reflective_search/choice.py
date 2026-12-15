"""Cost an adaptive choice by paired replay of precomputed, independent trials."""
import argparse
from collections import Counter, defaultdict
import csv
import itertools
import lzma
from pathlib import Path
import random
import re
import runpy
import subprocess

HERE = Path(__file__).resolve().parent
ar = runpy.run_path(str(HERE / "archive-return.py"))
STATES = ar["STATES"]
CALIBRATION = {"validation": 192, "typed": 137}
PANEL = ("transfer", "shift", "compose")
SIZES = [4, 12, 32, 96, None]
FLAGS = ("flags", "types", "pull", "words", "full")
METHODS = [("global", "constant"), ("signature", "table"), *itertools.product(FLAGS, ("table", "solve"))]
SEED = 202612138
RANK = {"checked": 1, "wrong": -1, "miss": 0}


def ordered(kinds):
    return [f"{k}-{i:05}" for k in kinds for i in range(kinds[k])]


def samples():
    rng = random.Random(SEED)
    sequences = [ordered({source: n}) for source, n in CALIBRATION.items()]
    for lst in sequences:
        rng.shuffle(lst)
    lessons = {}
    for n in SIZES:
        keys = [k for lst in sequences for k in lst[:n]]
        lessons[len(keys)] = keys
    return lessons


def table(path):
    with (lzma.open(path, "rt") if path.suffix == ".xz" else path.open()) as f:
        return list(csv.DictReader(f, delimiter="\t"))


def rows(path):
    out = {}
    for r in table(path):
        assert r["task"] not in out
        out[r["task"]] = {k: v if k in ("task", "sig") else int(v) for k, v in r.items()}
    return out


def gain(a, b):
    # Integer form of the existing TRIAL-GAIN, in multiples of 1/10M
    # of a case's allowance. Do not reward an unusually fast miss.
    x, y = RANK[a["verdict"]], RANK[b["verdict"]]
    bonus = int(a["search"]) - int(b["search"]) if x == y == 1 else 0
    group = "x5" if a["sample"] == "validation" else "typed"
    assert a["sample"] in CALIBRATION
    return 10000000 * (y-x) + bonus * (10000000 // ar["BUDGET"][group])


def scan(a, state):
    stem = a.features / state
    with stem.with_suffix(".tsv").open("x") as out, stem.with_suffix(".log").open("x") as log:
        subprocess.run(["sbcl", "--dynamic-space-size", "7000", "--script", HERE / "choice-scan.lisp",
                        a.initial.resolve() / state[:-3] / "h01.sexp",
                        a.inputs.resolve() / "cases.sexp", a.inputs.resolve() / "cross.sexp"],
                       cwd=a.run, stdout=out, stderr=log, check=True)


def fit(kernel, target, features, left, right, training, test, before):
    # Scores and judgments on test cases are not passed to Lisp.
    def form(i, outcome=False):
        r = features[i]
        sig = re.sub(r"[a-z]+", lambda m: ":" + m[0], r["sig"])
        if outcome:
            return f'({sig} {r["bits"]} {gain(left[i], right[i])})'
        return f'("{i}" {sig} {r["bits"]})'

    lessons, questions = target.with_suffix(".train"), target.with_suffix(".test")
    with lessons.open("w") as out:
        for n, keys in training.items():
            print("(", n, *(form(i, True) for i in keys), ")", file=out)
    questions.write_text("".join(form(i) + "\n" for i in test))
    with target.with_suffix(".tsv").open("w") as f, target.with_suffix(".log").open("w") as log:
        subprocess.run(["sbcl", "--dynamic-space-size", "6000", "--script", HERE / "choice-fit.lisp",
                        lessons.resolve(), questions.resolve(), before], cwd=kernel, stdout=f, stderr=log, check=True)


def read_fee(kind, features, keys, charged):
    fee = Counter()
    if kind == "global":
        return fee
    for i in keys:
        f = features[i]
        if kind == "signature":
            fee["read"] += len(f["sig"].split())
            continue
        fee["read"] += f["read"]
        if kind in ("types", "pull", "full") and f["sig"] not in charged:
            charged.add(f["sig"])
            fee["interface"] += f["interface"]
        if kind in ("words", "full"):
            fee["words"] += f["words"]
        if kind in ("pull", "full"):
            fee["probe"] += f["probe"]
    return fee


def panels(data):
    for name, selected in (("x5", PANEL[:2]), ("compose", PANEL[2:]), ("all", PANEL)):
        yield name, sorted(i for i in data if data[i]["sample"] in selected)


def analyze(state, base, data, f, before):
    old = data[before]
    training = samples()
    test = dict(panels(old))["all"]
    policies = table(base.with_suffix(".log"))
    actions = defaultdict(dict)
    for r in table(base.with_suffix(".tsv")):
        k = int(r["n"]), r["features"], r["method"]
        i = r["task"]
        assert r["view"] in data and i not in actions[k]
        actions[k][i] = r["view"], int(r["decision"])
    assert len(policies) == len(training) * len(METHODS) == len(actions)
    setup = dict.fromkeys(data, 0)
    for view, d in data.items():
        # Each source has its own preparations. This charges for all
        # available signatures even for the smallest training subsets.
        for kinds in (("validation", "transfer", "shift"), ("typed", "compose")):
            setup[view] += max(int(r["setup"]) for r in d.values() if r["sample"] in kinds)
    books = {r["book"] for r in f.values()}
    assert len(books) == 1
    for model in policies:
        n, flags, method = int(model["n"]), model["features"], model["method"]
        decisions = actions[n, flags, method]
        assert decisions.keys() == set(test)
        train = training[n]
        study = sum(int(rows[i]["total"]) + int(rows[i]["judge"]) for rows in data.values() for i in train)
        charged = set()
        earlier = read_fee(flags, f, train, charged)
        book = next(iter(books)) if flags in ("words", "full") else 0
        learn = book + study + sum(earlier.values()) + int(model["fit"]) + sum(setup.values())
        chosen = {i: data[v][i] for i, (v, _) in decisions.items()}
        for name, ids in panels(old):
            paid = read_fee(flags, f, ids, charged.copy())
            choose = sum(decisions[i][1] for i in ids)
            bill = sum(paid.values()) + choose
            counts = ar["counts"](chosen, ids)
            # CPU is a property of specific trials. Do not claim that a
            # sum of timings is an end-to-end measurement of this policy.
            counts.pop("cpu-us")
            base_row = dict(state=state, before=before, sample=n, features=flags, method=method, panel=name,
                            alternate=sum(decisions[i][0] == "archive" for i in ids),
                            setup=sum(setup.values()), validation=study, book=book, observe=sum(earlier.values()),
                            fit=model["fit"], formula=model["model"], default=model["default"],
                            acquisition=learn, read=paid["read"], interface=paid["interface"],
                            words=paid["words"], probe=paid["probe"], decision=choose, extra=bill, **counts)
            base_row["use"] = counts["total"] + bill
            base_row["combined"] = base_row["use"] + learn
            for view, reference in data.items():
                paired = ar["pair"](reference, chosen, ids)
                base_row.update({view + "_" + key: v for key, v in paired.items() if key != "changed"})
                base_row[view + "_repeated"] = paired["saved"] - bill
                base_row[view + "_net"] = paired["saved"] - bill - learn + setup[view]
            yield base_row


def compare_state(a, state, data, output, raw, logs, acts):
    if a.run and not a.reuse_features:
        scan(a, state)
    f = rows(a.features / (state + ".tsv"))
    assert f.keys() == data[a.base].keys() == data["archive"].keys()
    assert len(f) == 1141
    assert all(r["sig"] == data[a.base][k]["sig"] == data["archive"][k]["sig"] for k, r in f.items())
    raw.extend(dict(state=state, **f[i]) for i in sorted(f))
    logs.append(state + "\t" + (a.features / (state + ".log")).read_text().strip())
    base = a.work / state
    if a.run:
        fit(a.run, base, f, data[a.base], data["archive"], samples(), sorted(
            i for i in f if data["archive"][i]["sample"] in PANEL), a.base)
    output.extend(analyze(state, base, data, f, a.base))
    acts.extend(dict(state=state, **r) for r in table(base.with_suffix(".tsv")))


def summarize(a):
    groups = defaultdict(lambda: defaultdict(dict))
    for r in table(a.source / "decisions.tsv.xz"):
        if r["view"] in (a.base, "archive"):
            for key in ("search", "verify", "judge", "setup", "total", "size", "cpu-us"):
                r[key] = int(r[key])
            groups[r["state"]][r["view"]][r["task"]] = r
    a.work.mkdir(exist_ok=True, parents=True)
    a.features.mkdir(exist_ok=True, parents=True)
    a.out.mkdir(exist_ok=True, parents=True)
    summary, features, logs, acts = [], [], [], []
    for state in STATES:
        compare_state(a, state, groups[state], summary, features, logs, acts)
    ar["table"](a.out / "summary.tsv", summary)
    ar["table"](a.out / "profiles.tsv.xz", features)
    ar["table"](a.out / "actions.tsv.xz", acts)
    (a.out / "books.txt.xz").write_bytes(lzma.compress(("\n".join(logs)+"\n").encode()))
    if a.compare:
        for name in ("summary.tsv", "profiles.tsv.xz", "actions.tsv.xz", "books.txt.xz"):
            assert (a.out / name).read_bytes() == (a.compare / name).read_bytes(), name
    print(len(summary), "comparisons,", len(acts), "unlabeled decisions.")


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    for name in ("source", "features", "work", "out"):
        p.add_argument(name, type=Path)
    p.add_argument("--run", type=Path, help="history2/v2")
    p.add_argument("--initial", type=Path)
    p.add_argument("--inputs", type=Path)
    p.add_argument("--base", choices=["native", "bank"], default="native")
    p.add_argument("--reuse-features", action="store_true")
    p.add_argument("--compare", type=Path)
    summarize(p.parse_args())
