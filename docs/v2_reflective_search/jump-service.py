"""Compare the search interventions on the integrated selector's actual visits."""
from argparse import ArgumentParser
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import runpy
import subprocess
import sys

D = Path(__file__).resolve().parent
s = runpy.run_path(str(D / "selection.py"))
T, read = s["T"], s["read"]
METHODS = ("tree", "memo", "root", "jump", "memo-jump", "root-jump")
ref = T / "typed"


def run(tree, out, jobs):
    out.mkdir(parents=True)
    options = []
    for panel, (program, _, count) in s["panels"].items():
        sample = out.parent / (panel + ".sexp")
        subprocess.run([sys.executable, "-I", D / (program + ".py"), sample], check=True)
        for i in range(count):
            options.append((ref / panel / "trials" / f"{i}.tsv", "examples", sample, i, count, 5000000))
    for suite in ("public/eclist", "public/lf250", "public/1darc", "x7-lifted"):
        for role in ("lib", "cold"):
            options.append((ref / "public" / (Path(suite).name + "-" + role + ".tsv"),
                            "public", suite, role, "all", 3000000))

    def price(cmd):
        method, (file, panel, *args) = cmd
        dest = out / method / file.relative_to(ref)
        dest.parent.mkdir(parents=True, exist_ok=True)
        print(dest, flush=True)
        with dest.open("x") as f:
            subprocess.run(["sbcl", "--dynamic-space-size", "12000", "--script", D / "jump-service.lisp",
                            panel, method, *map(str, args), "select"], cwd=tree / "v2", stdout=f, check=True)
    with ThreadPoolExecutor(max_workers=jobs) as pool:
        list(pool.map(price, [(m, opt) for opt in options for m in METHODS]))


def validate(out, public):
    totals, changes = defaultdict(list), []
    files = sorted((ref / "public").glob("*.tsv") if public else ref.glob("*/trials/*.tsv"))
    assert len(files) == (8 if public else sum(g[2] for g in s["panels"].values()))
    for file in files:
        relative = file.relative_to(ref)
        base = [x for x in read(file) if x["method"] == "select"]
        assert base
        data = {m: read(out / m / relative) for m in METHODS}
        assert data["tree"] == base, relative
        for rows in zip(*data.values(), strict=True):
            common = rows[0]
            for r in rows:
                assert all(r[k] == common[k] for k in ("suite", "dictionary", "i", "name"))
                assert r["method"] == "select" and r["d-unverified"] == "0" and r["verdict"] != "defect"
                assert 0 <= int(r["d-paid"]) <= int(r["work"]) <= min(
                    int(r["paid"]), 3_000_000 if public else 5_000_000)
            tag = file.stem if public else relative.parts[0] + "/" + common["suite"]
            s["compare"](totals, changes, [tag, "all"],
                         {m: dict(r, method=m) for m, r in zip(METHODS, rows)},
                         [("tree", m) for m in METHODS] + [("root", "root-jump")])
    assert len(totals["all", "tree", "tree"]) == (2974 if public else 1184)
    s["summary"](out, totals, changes, public)


if __name__ == "__main__":
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("out", type=Path)
    parser.add_argument("--tree", type=Path)
    parser.add_argument("--jobs", type=int, default=3)
    o = parser.parse_args()
    if o.tree:
        run(o.tree.resolve(), o.out.resolve(), o.jobs)
    validate(o.out, False)
    validate(o.out, True)
