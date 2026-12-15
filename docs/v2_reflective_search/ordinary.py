"""Paired mask trials. The lifted panel uses the same reader as projection.py."""
from argparse import ArgumentParser
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from itertools import product
import lzma
from pathlib import Path
import re
import runpy
import shutil
from subprocess import run
from tempfile import TemporaryDirectory

HERE = Path(__file__).resolve().parent
replace = runpy.run_path(str(HERE / "projection.py"))["replace_once"]
table = runpy.run_path(str(HERE / "archive-return.py"))["table"]
PANELS = {"x4": ("battery.sexp", 50000000), "lifted": ("x7-lifted.sexp", 15000000)}
ARMS = ("early", "wake")
METHODS = ("list", "masks")


def launch(opts, spec):
    panel, arm, strategy = spec
    target = opts.inputs / "-".join(spec)
    with TemporaryDirectory() as tmp:
        scratch = Path(tmp)
        gates = scratch / "gates"
        local = gates / "results"
        local.mkdir(parents=True)
        (local / "tasks").symlink_to(opts.data.resolve() / "gates/results/tasks", target_is_directory=True)
        for path in opts.run.glob("*.lisp"):
            shutil.copyfile(path, scratch / path.name)
        for name in ("common.lisp", "ladder.lisp", "library.sexp"):
            shutil.copyfile(opts.run / "gates" / name, gates / name)
        script = (opts.run / "gates/x4.lisp").read_text()
        reader, budget = PANELS[panel]
        if panel == "lifted":
            script = replace(script, "tasks/battery.sexp", "tasks/" + reader)
            script = replace(script, "(oddp (incf k))", "t")
            script = replace(script, ":operators (getf form :operators)", ":operators 0")
        start = "(multiple-value-bind (arms numbers) (arguments)"
        flag = "t" if strategy == "list" else ":masks"
        (gates / "x4.lisp").write_text(replace(script, start, f"(setf *use-conflict-cuts* {flag})\n" + start))
        with target.with_suffix(".log").open("x") as log:
            run(["sbcl", "--dynamic-space-size", "7000", "--script", "gates/x4.lisp", arm, "99999", str(budget)],
                cwd=scratch, stdout=log, stderr=log, check=True)
        shutil.copyfile(local / f"x4-{arm}.txt", target.with_suffix(".txt"))


def measured(inputs, spec):
    path = inputs / "-".join(spec)
    bills = [l for l in path.with_suffix(".log").read_text().splitlines() if l.startswith("work on the held-out")]
    charges = {k: int(v.replace(",", "")) for k, v in re.findall(r"([\w-]+) ([0-9,]+)", bills[0])}
    rows = []
    for l in path.with_suffix(".txt").read_text().splitlines():
        left, reference, program = l.split(" | ")
        task, _, split, verdict, cells, _ = left.split()
        assert split == "held-out" and int(cells) <= PANELS[spec[0]][1]
        rows.append(dict(task=task, verdict=verdict, cells=int(cells), program=program))
    assert rows and len(rows) == len({r["task"] for r in rows})
    return rows, charges


def analyze(a):
    rows, summary = [], []
    for panel, arm in product(PANELS, ARMS):
        ref = None
        for strategy in METHODS:
            current, charges = measured(a.inputs, (panel, arm, strategy))
            ref = ref or current
            counts = Counter()
            tag = dict(panel=panel, arm=arm, strategy=strategy)
            for x, y in zip(ref, current, strict=True):
                assert x["task"] == y["task"]
                rows.append(dict(**tag, **y))
                counts[y["verdict"]] += 1
                counts["cells"] += y["cells"]
                counts["changed"] += x["verdict"] != y["verdict"]
                counts["programs"] += x["program"] != y["program"]
                counts["cheaper"] += y["cells"] < x["cells"]
                counts["dearer"] += y["cells"] > x["cells"]
            assert sum(charges.values()) == counts["cells"]
            summary.append(dict(**tag, n=len(current),
                                **{k: counts[k] for k in ("sound", "impostor", "changed", "programs", "cheaper",
                                                          "dearer", "cells")},
                                **{k: charges.get(k, 0) for k in ("cut", "masks", "dependency")}))
    a.out.mkdir(exist_ok=True, parents=True)
    table(a.out / "ordinary.tsv.xz", rows)
    table(a.out / "ordinary.tsv", summary)
    if a.compare:
        for file in ("ordinary.tsv.xz", "ordinary.tsv"):
            assert (a.out / file).read_bytes() == (a.compare / file).read_bytes()


if __name__ == "__main__":
    cli = ArgumentParser(description=__doc__)
    cli.add_argument("inputs", type=Path)
    cli.add_argument("out", type=Path)
    cli.add_argument("--run", type=Path)
    cli.add_argument("--data", type=Path)
    cli.add_argument("--jobs", type=int, default=1)
    cli.add_argument("--compare", type=Path)
    a = cli.parse_args()
    if a.run:
        a.inputs.mkdir(parents=True)
        with ThreadPoolExecutor(max_workers=a.jobs) as pool:
            list(pool.map(lambda x: launch(a, x), product(PANELS, ARMS, METHODS)))
    analyze(a)
