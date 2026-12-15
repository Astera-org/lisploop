"""Recompile published program texts against four fresh copies of their source states."""
from argparse import ArgumentParser
from collections import defaultdict
import csv
import json
import lzma
from pathlib import Path
import runpy
import subprocess

HERE = Path(__file__).resolve().parent
table = runpy.run_path(str(HERE / "archive-return.py"))["table"]


def audit(a):
    tasks = json.loads(a.sample.with_suffix(".json").read_text())
    with lzma.open(a.results / "probes.tsv.xz", "rt") as file:
        rows = list(csv.DictReader(file, delimiter="\t"))
    groups = defaultdict(list)
    first = {}
    for r in rows:
        k = int(r["id"].split("-")[-1])
        assert r["review"] != "unverified" and tasks[k]["id"] == k
        first.setdefault((r["state"], k), r)
        if r["review"] == "solved":
            assert r["truth"] in ("checked", "wrong")
            groups[r["state"]].append((k, r))
        else:
            assert r["truth"] == "miss"
    assert len(groups) == 4
    data, changes = [], []
    a.temp.mkdir(parents=True, exist_ok=True)
    for state, emitted in groups.items():
        src = a.temp / (state + ".sexp")
        src.write_text("".join(
            f"({k} :{r['mode']} :{r['truth']} {r['judge']} {r['program']})\n" for k, r in emitted))
        run = subprocess.run(["sbcl", "--dynamic-space-size", "6000", "--script", HERE / "recompile.lisp",
                              a.states / state / "h01.sexp", a.sample.with_suffix(".sexp"), src],
                             cwd=a.run, check=True, capture_output=False, stdout=subprocess.PIPE, text=True)
        checks = csv.DictReader(run.stdout.splitlines(), delimiter="\t")
        for (k, r), check in zip(emitted, checks, strict=True):
            assert int(check["index"]) == k and all(check[h] == r[h] for h in ("mode", "truth", "judge"))
            base = first[state, k]
            meta = tasks[k]
            check.update(state=state, recipe=meta["recipe"], group=meta["group"], kind=meta["kind"],
                         base=base["truth"], winner=r["winner"], program=r["program"])
            data.append(check)
            if base["truth"] != "wrong" and check["truth"] == "wrong":
                changes.append(check)
    table(a.output / "recompiled.tsv.xz", data)
    table(a.output / "new-errors.tsv", changes or [dict.fromkeys(data[0], "")])
    print(len(data), "programs recompiled.", len(changes), "new wrong answers.")
    if a.compare:
        for name in ("recompiled.tsv.xz", "new-errors.tsv"):
            assert (a.output / name).read_bytes() == (a.compare / name).read_bytes()


if __name__ == "__main__":
    p = ArgumentParser(description=__doc__)
    for name in ("sample", "results", "run", "states", "temp", "output"):
        p.add_argument(name, type=lambda s: Path(s).resolve())
    p.add_argument("--compare", type=Path)
    audit(p.parse_args())
