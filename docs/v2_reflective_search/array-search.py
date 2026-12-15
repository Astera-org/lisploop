"""Blind and interactive reindexing and value synthesis on ranks one to three."""
import argparse
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
import csv
from itertools import product
import lzma
from pathlib import Path
import runpy
import subprocess

HERE = Path(__file__).resolve().parent
table = runpy.run_path(str(HERE / "archive-return.py"))["table"]
TASKS = {"coordinate": 228, "value": 216, "moving": 192, "shifted": 288, "vanishing": 192}
ARMS = ("pullback", "factor-single", "factor-direct", "factor-scan", "factor", "pullback-rect", "factor-rect")
MODES = ("blind", "batch")


def replay(args, item):
    name, view, mode = item
    carry = view.endswith("-carry")
    if carry and (name == "coordinate" or mode != "batch"):
        raise ValueError("Carry comparison is defined for batch value trials")
    view = view.removesuffix("-carry")
    cmd = ["sbcl", "--dynamic-space-size", "6000", "--script", HERE / (name + "-transfer.lisp"),
           view.removesuffix("-rect")]
    if name != "coordinate":
        cmd.append(str(args.budget))
    if mode != "blind":
        cmd.append("carry" if carry else mode)
    if view.endswith("-rect"):
        cmd.append("--rectangles")
    prefix = args.inputs / "-".join(item)
    with prefix.with_suffix(".tsv").open("x") as out, prefix.with_suffix(".log").open("x") as log:
        subprocess.run(cmd, cwd=args.run, stdout=out, stderr=log, check=True)


def examples(inputs, name, view, mode, budget):
    raw = inputs / "-".join([name, view, mode])
    assert not raw.with_suffix(".log").read_bytes()
    with raw.with_suffix(".tsv").open() as file:
        fields = next(file).split()
        fields = ["search" if f == "cells" else f for f in fields]
        for line in file:
            row = dict(zip(fields, line.rstrip("\n").split(" ", len(fields)-1), strict=True))
            assert row.pop("arm") == view.removesuffix("-carry").removesuffix("-rect")
            ident = ("id", "repeats") if name == "coordinate" else ("axis", "layout", "rule", "width")
            key = "-".join(row.pop(k) for k in ("rank", *ident))
            cpu = float(row.pop("cpu").replace("d", "e"))
            for k in ("complete", "cuts", "eliminated", "blocked"):
                row.setdefault(k, "")
            assert 0 < int(row["search"]) <= min(int(row["charged"]), budget)
            if mode == "batch":
                assert row["search"] == row["charged"]
            else:
                assert row["oracle"] == row["added"] == "0"
            if row["verdict"] in ("sound", "wrong"):
                assert int(row["judge"]) > 0 and row["program"] != "-"
            yield dict(task=name, mode=mode, view=view, key=key, **row), cpu


def score(group, baseline):
    diff = Counter()
    for (a, _), (b, _) in zip(group, baseline, strict=True):
        assert a["key"] == b["key"]
        diff["gained"] += a["verdict"] == "sound" != b["verdict"]
        diff["lost"] += b["verdict"] == "sound" != a["verdict"]
        for k in ("verdict", "program", "winner"):
            diff["changed_"+k] += a[k] != b[k]
    return diff


def analysis(a):
    data, summary, timing = [], [], []
    for name, mode in product(a.panels, a.modes):
        runs = {view: list(examples(a.inputs, name, view, mode, a.budget)) for view in a.arms}
        for view, group in runs.items():
            rows = [row for row, _ in group]
            assert len(group) == len({row["key"] for row in rows}) == TASKS[name]
            tag = dict(task=name, mode=mode, view=view)
            data.extend(rows)
            timing.append(dict(**tag, cpu="%.6f" % sum(c for _, c in group)))
            counts = Counter(r["verdict"] for r in rows)
            scorecard = {k: counts[k] for k in ("sound", "wrong", "underdetermined", "unsolved", "budget")}
            assert sum(scorecard.values()) == TASKS[name]
            totals = {k: sum(int(r[k]) for r in rows) for k in
                      ("search", "charged", "judge", "route", "rounds", "added", "oracle")}
            summary.append(dict(**tag, **scorecard, **totals, **score(group, runs[a.baseline])))
    a.out.mkdir(parents=True, exist_ok=True)
    table(a.out / "arrays.tsv.xz", data)
    table(a.out / "arrays.tsv", summary)
    table(a.out / "array-cpu.tsv", timing)
    if a.compare:
        with lzma.open(a.compare / "arrays.tsv.xz", "rt") as f:
            assert list(csv.DictReader(f, delimiter="\t")) == data
        assert (a.compare/"arrays.tsv").read_bytes() == (a.out/"arrays.tsv").read_bytes()


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("inputs", type=Path)
    ap.add_argument("out", type=Path)
    ap.add_argument("--run", type=Path, help="v2 directory for executing trials again")
    ap.add_argument("--jobs", type=int, default=1)
    ap.add_argument("--arms", nargs="+", default=ARMS)
    ap.add_argument("--baseline", default="factor")
    ap.add_argument("--modes", nargs="+", choices=MODES, default=MODES)
    ap.add_argument("--panels", nargs="+", choices=TASKS.keys(), default=("coordinate", "value"))
    ap.add_argument("--budget", type=int, default=2000000)
    ap.add_argument("--compare", type=Path)
    args = ap.parse_args()
    if args.budget != 2000000 and "coordinate" in args.panels:
        ap.error("Coordinate study uses a fixed limit of two million.")
    if args.run:
        args.inputs.mkdir(parents=True, exist_ok=True)
        with ThreadPoolExecutor(max_workers=args.jobs) as pool:
            list(pool.map(lambda item: replay(args, item), product(args.panels, args.arms, args.modes)))
    analysis(args)


if __name__ == "__main__":
    main()
