"""Check the unusable-call control and match historical isolated trials."""
import argparse
import csv
from pathlib import Path
import runpy
import subprocess

D = Path(__file__).resolve().parent
S = runpy.run_path(str(D / "isolated.py"))


def load(f):
    with f.open() as stream:
        return list(csv.DictReader(stream, delimiter="\t"))


def run(o):
    src = o.kernel.resolve()
    solver = o.solver.resolve() if o.solver else src
    train = runpy.run_path(str(src / "gates/x5.py"))
    data = o.dest / "raw"
    if o.run:
        data.mkdir(parents=True)
    previous = o.prior / "raw"
    keep = []
    for cap in S["CAPS"]:
        for seed in S["SEEDS"]:
            identity, _ = S["source"](train, src / "gates/results", seed)
            path = data.resolve() / f"{seed}-{cap}.tsv"
            if o.run:
                subprocess.run(["sbcl", "--dynamic-space-size", "7000", "--script", D/"inactive.lisp",
                                src / f"gates/results/v{seed}/state.sexp", identity, str(cap), path], cwd=solver, check=True)
            rows = load(path)
            assert len(rows) == 10
            real = rows[1]["names"]
            assert real.startswith("disc") and rows[0]["kind"] == "base"
            key = ["verdicts", "costs", "uses"]
            for i, r in enumerate(rows):
                assert int(r["seed"]) == seed and int(r["cap"]) == cap
                arm = S["compare"](rows[0], r)
                assert not arm["calls"]
                if i:
                    label = ("enabled", "traditional", "inactive")[(i-1)//3]
                    action = "branch" if label == "enabled" else "off"
                    assert r["kind"] == label and r["consumer"] == action
                    assert r["names"] == (real, "unplaceable", "unasked")[(i-1)%3]
                    if r["names"] == real and label != "inactive":
                        old, = (x for x in load(previous / f"{seed}-{action}-{cap}.tsv")
                                if x["kind"] == "lifted" and x["names"] == real)
                        assert all(r[k] == old[k] for k in key + ["work", "callback", "demand"])
                keep.append(dict(arm, moved=sum(a!=b for a,b in zip(rows[0]["costs"].split(","),
                                                                    r["costs"].split(",")))))
    S["write"](o.dest / "ineligible.tsv", keep)


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("kernel", type=Path)
    p.add_argument("prior", type=Path)
    p.add_argument("dest", type=Path)
    p.add_argument("--solver", type=Path, help="Alternative service kernel on the same states")
    p.add_argument("--run", action="store_true")
    run(p.parse_args())
