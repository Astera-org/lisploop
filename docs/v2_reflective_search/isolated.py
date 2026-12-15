"""Replay and compare paired admission trials without opening any transfer cases."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import csv
import json
from pathlib import Path
import runpy
import subprocess
import sys
import tarfile
from types import SimpleNamespace

HERE = Path(__file__).resolve().parent
SEEDS = (45247, 50417)
CAPS = (1000000, 5000000)
ACTIONS = ("off", "branch")
EXPERIMENT = runpy.run_path(str(HERE / "integrated.py"))
SNAPSHOT = runpy.run_path(str(HERE / "pilot.py"))
FILES = ("manifest.json", "state.sexp", "process.jsonl", "events.sexp")


def train(kernel, seed):
    folder = "gates/results/v" + str(seed)
    cmd = [sys.executable, "-I", "gates/x5.py", "--out", folder, "--seed", str(seed),
           "--heap", "14000", "--steps", "1600", *EXPERIMENT["VARIANTS"]["f"]]
    with (kernel / (folder+".log")).open("x") as log:
        subprocess.run(cmd, cwd=kernel, stdout=log, stderr=subprocess.STDOUT, check=True)


def source(tool, base, seed):
    folder = base / f"v{seed}"
    args = dict(seed=seed, panel=24, batch=24, budget=5000000, trial=1000000, staged=False,
                transport=True, packed=True, split=True, joint=False, nominate_uses=False,
                acquisition="roots", admission="general-first", confirm_model=False, sections="off",
                relations=False, rank_retries=False, select_inputs=True, open_calls=True, infer_callbacks=True)
    fresh, identity = tool["fingerprint"](SimpleNamespace(sbcl="sbcl", **args))
    assert fresh == (folder / "manifest.json").read_text()
    receipt = json.loads((folder / "process.jsonl").read_text())
    assert receipt["status"] == 0 and not receipt["resume"] and receipt["steps"] == 1600
    n, wall, cpu, work = SNAPSHOT["checkpoint"](tool, folder, "state", identity)
    assert n == 1600
    return identity, dict(seed=seed, jobs=n, wall=wall, cpu=cpu, work=work)


def trial(kernel, solver, directory, digests, item):
    seed, mode, cap = item
    out = (directory / f"{seed}-{mode}-{cap}.tsv").resolve()
    args = [kernel / f"gates/results/v{seed}/state.sexp", digests[seed], mode, str(cap), out]
    subprocess.run(["sbcl", "--dynamic-space-size", "8500", "--script", HERE / "isolated.lisp", *args],
                   cwd=solver, check=True)


def compare(before, r):
    rank = {"checked": 1, "miss": 0, "wrong": -1}
    def parse(row):
        status = row["verdicts"].split(",")
        costs = list(map(int, row["costs"].split(",")))
        called = list(map(int, row["uses"].split(",")))
        assert len(status) == len(costs) == len(called) == 64
        assert all(0 <= c <= int(row["cap"]) for c in costs)
        assert all(x == 0 or (x == 1 and s == "checked") for s, x in zip(status, called))
        return status, costs, called
    a, p, _ = parse(before)
    b, q, used = parse(r)
    delta = [rank[y]-rank[x] for x, y in zip(a, b)]
    saved = sum(p)-sum(q)
    common = [i for i, s in enumerate(b) if s == a[i] == "checked"]
    mutual = sum(p[i]-q[i] for i in common)
    ok = min(delta) >= 0 and (max(delta)>0 or (saved>0 and mutual>0))
    assert int(r["passes"]) == int(ok)
    assert int(r["callback"])+int(r["demand"]) <= sum(q) <= int(r["work"])
    assert r["consumer"] == "branch" or int(r["callback"]) == 0
    return dict({k: v for k, v in r.items() if k not in ("verdicts", "costs", "uses")},
                checked=b.count("checked"), wrong=b.count("wrong"), calls=sum(used),
                gains=sum(x=="checked"!=y for x, y in zip(b, a)),
                losses=sum(x=="checked"!=y for x, y in zip(a, b)),
                new_wrong=sum(x=="wrong"!=y for x, y in zip(b, a)),
                fixes=sum(x=="wrong"!=y for x, y in zip(a, b)),
                added_calls=sum(used[i] for i in range(64) if a[i]!="checked"),
                dominated=int(min(delta)<0), common=len(common), common_saved=mutual, paid=sum(q), saved=saved)


def write(out, rows):
    with out.open("w") as f:
        w = csv.DictWriter(f, fieldnames=list(rows[0]), delimiter="\t", lineterminator="\n")
        w.writeheader()
        w.writerows(rows)


def report(o, items):
    out, grouped = [], []
    seen = {}
    for seed, mode, cap in items:
        key = dict(seed=seed, consumer=mode, cap=cap)
        with (o.output / "raw" / f"{seed}-{mode}-{cap}.tsv").open() as f:
            rows = list(csv.DictReader(f, delimiter="\t"))
        assert rows[0]["kind"] == "base" and all(all(r[k] == str(v) for k,v in key.items()) for r in rows)
        block = [compare(rows[0], r) for r in rows]
        sample = [(r["kind"], r["names"], r["campaign"], r["nominations"], r["active"]) for r in block]
        assert sample == seen.setdefault(seed, sample)
        assert len(block) >= 5
        count = (len(block)-3)//2
        for kind in ("lifted", "other"):
            singles = [r for r in block if r["kind"] == kind]
            wide, = [r for r in block if r["kind"] == "all-"+kind]
            names = [r["names"] for r in singles]
            assert len(singles) == len(set(names)) == count and names == wide["names"].split(",")
            grouped.append(dict(key, kind=kind, n=count, active=sum(int(r["active"]) for r in singles),
                considered=sum(int(r["campaign"])>0 for r in singles),
                nominated=sum(int(r["nominations"])>0 for r in singles),
                used=sum(r["calls"]>0 for r in singles), calls=sum(r["calls"] for r in singles),
                new_calls=sum(r["added_calls"] for r in singles),
                vetoed=sum(r["dominated"] for r in singles),
                passes=sum(int(r["passes"]) for r in singles),
                passing_calls=sum(int(r["passes"]) and r["calls"]>0 for r in singles),
                work=sum(int(r["work"]) for r in singles), wide_calls=wide["calls"], wide_pass=wide["passes"],
                wide_saved=wide["saved"], wide_gains=wide["gains"], wide_losses=wide["losses"]))
        out.extend(block)
    write(o.output / "trials.tsv", out)
    write(o.output / "totals.tsv", grouped)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("kernel", type=Path)
    p.add_argument("output", type=Path)
    p.add_argument("--jobs", type=int, default=2)
    p.add_argument("--solver", type=Path, help="Alternative service kernel (fixed states only)")
    p.add_argument("--train", action="store_true")
    p.add_argument("--run", action="store_true")
    p.add_argument("--pack", type=Path, help="New archive of the two training runs")
    o = p.parse_args()
    o.kernel = o.kernel.resolve()
    assert not (o.train and o.solver)
    solver = o.solver.resolve() if o.solver else o.kernel
    base = o.kernel / "gates/results"
    tool = runpy.run_path(str(o.kernel / "gates/x5.py"))
    o.output.mkdir(exist_ok=True, parents=True)
    items = [(s,m,k) for k in CAPS for s in SEEDS for m in ACTIONS]
    with ThreadPoolExecutor(max_workers=o.jobs) as pool:
        if o.train:
            list(pool.map(lambda s: train(o.kernel, s), SEEDS))
        records = {s: source(tool, base, s) for s in SEEDS}
        write(o.output / "learning.tsv", [r for _,r in records.values()])
        if o.pack:
            with tarfile.open(o.pack, "x:xz") as bundle:
                for seed in SEEDS:
                    for k in FILES:
                        name = f"v{seed}/"+k
                        path = base / name
                        info = tarfile.TarInfo(name)
                        info.size = path.stat().st_size
                        with path.open("rb") as body:
                            bundle.addfile(info, body)
        if o.run:
            folder = o.output / "raw"
            folder.mkdir()
            identities = {s:v[0] for s,v in records.items()}
            list(pool.map(lambda item: trial(o.kernel, solver, folder, identities, item), items))
    report(o, items)


if __name__ == "__main__":
    main()
