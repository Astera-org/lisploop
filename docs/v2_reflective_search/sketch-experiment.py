"""Replay typed program transfer in the full solver, including all failed searches."""
from argparse import ArgumentParser
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
import csv
from pathlib import Path
import subprocess
import sys

D = Path(__file__).resolve().parent
PANELS = {"recurrences": ("recurrences", 128, ("last", "trace")),
          "extra": ("guards", 192, ("last", "trace")),
          "pairs": ("joint", 96, ("fold", "each", "call")),
          "selectors": ("select", 128, ("last", "trace"))}
DEVELOP = ("off", "first", "single", "score", "many", "support", "both", "root", "first-jump")


def read(file):
    with file.open() as f:
        yield from csv.DictReader(f, delimiter="\t")


def write(file, rows):
    with file.open("w") as f:
        w = csv.DictWriter(f, list(rows[0]), delimiter="\t", lineterminator="\n")
        w.writeheader()
        w.writerows(rows)


def generate(out, seed):
    out.mkdir(parents=True, exist_ok=True)
    for i, (name, (gen, n, suites)) in enumerate(PANELS.items()):
        file = out / (name + ".sexp")
        subprocess.run([sys.executable, "-I", D / ("make-" + gen + ".py"),
                        file, "--seed", str(seed + i)], check=True)
        assert len(file.read_text().splitlines()) == n * len(suites)


def study(out, tree, samples, teachers, methods, jobs, shards):
    out.mkdir(parents=True)
    lessons = sorted(teachers.glob("*-teachers.sexp"))
    assert len(lessons) == 4
    def run(which):
        panel, part = which
        name = f"{panel}-{part}"
        data = samples / (panel + ".sexp")
        print(name, flush=True)
        with (out / (name + ".tsv")).open("x") as f:
            p = subprocess.run(["sbcl", "--noinform", "--dynamic-space-size", "10000", "--script",
                                D / "sketch-test.lisp", data, str(part), str(shards), "5000000",
                                ",".join(methods), *lessons], cwd=tree / "v2",
                               check=False, stdout=f, stderr=subprocess.PIPE, text=True)
        expected = "Training cost 17388929"
        if "closed" in methods or "grid-closed" in methods:
            expected += "\nClosed cost 3615821"
        if p.returncode or p.stderr.strip() != expected:
            raise ValueError(p.stderr)
    with ThreadPoolExecutor(max_workers=jobs) as pool:
        list(pool.map(run, [(panel, i) for i in range(shards) for panel in PANELS]))


def validate(file, panel, part, shards, methods):
    n, suites = PANELS[panel][1:]
    pending = {(s, i, m) for s in suites for i in range(part+1, n+1, shards) for m in methods}
    grouped = defaultdict(dict)
    for row in read(file):
        key, m = (row["suite"], int(row["id"])), row["method"]
        pending.remove((*key, m))
        grouped[key][m] = row
        cost = int(row["work"])
        assert 0 <= int(row["s-paid"]) + int(row["demands"]) <= cost <= 5_000_000
        assert cost <= int(row["paid"])
        assert row["s-unverified"] == "0" and row["verdict"] != "defect"
        if row["verdict"] == "sound":
            assert row["near"] == row["far"] == "96"
        if row["winner"] == "sketch" and row["program"] != "none":
            if m in ("closed", "grid-closed"):
                assert int(row["slots"]) == 0 and int(row["support"]) >= 1
            else:
                assert int(row["slots"]) > 0 and int(row["support"]) >= 2
            assert int(row["choices"]) > 0
        if m in ("off", "grid", "grid-joint", "grid-guarded"):
            assert not any(int(v) for k, v in row.items() if k.startswith("s-"))
    assert not pending, (file, len(pending))
    return grouped


def comparison(panel, method, rows, key="off"):
    better = worse = extra = fixed = changes = gained = lost = common = new = old = quiet = 0
    checked = incorrect = spent = baseline = reviewed = won = wins = wrong = 0
    by_slot = defaultdict(int)
    fees = defaultdict(int)
    for run in rows:
        a, b = run[key], run[method]
        va, vb = a["verdict"], b["verdict"]
        ca, cb = int(a["paid"]), int(b["paid"])
        changed = (va, a["program"]) != (vb, b["program"])
        changes += changed
        quiet += changed and b["winner"] != "sketch"
        checked += vb == "sound"
        incorrect += vb == "impostor"
        spent += cb
        baseline += ca
        reviewed += int(b["judge"])
        if vb == va == "sound":
            common += 1
            new += cb
            old += ca
            better += cb < ca
            worse += cb > ca
        gained += vb == "sound" and va != "sound"
        lost += va == "sound" and vb != "sound"
        extra += vb == "impostor" and va != "impostor"
        fixed += va == "impostor" and vb != "impostor"
        if b["winner"] == "sketch":
            won += 1
            wins += vb == "sound"
            wrong += vb == "impostor"
            by_slot[min(3, int(b["slots"]))] += vb == "sound"
        for k, v in b.items():
            if k.startswith("s-") or k == "demands":
                fees[k] += int(v)
    return dict(panel=panel, method=method, base=key, n=len(rows), checked=checked,
                wrong=incorrect, paid=spent, saved=baseline-spent, judge=reviewed, gains=gained,
                losses=lost, introduced=extra, removed=fixed, common=common, common_saved=old-new,
                cheaper=better, dearer=worse, changed=changes, outside=quiet, won=won,
                won_right=wins, won_wrong=wrong, one=by_slot[1], two=by_slot[2], more=by_slot[3], **fees)


def bundle(out, methods, shards):
    accum = defaultdict(list)
    diff = []
    for panel in PANELS:
        for part in range(shards):
            data = validate(out / f"{panel}-{part}.tsv", panel, part, shards, methods)
            for (suite, i), rows in sorted(data.items()):
                for bucket in ("all", panel, panel + "/" + suite):
                    accum[bucket].append(rows)
                ref = rows["off"]
                for arm, row in rows.items():
                    if (ref["verdict"], ref["program"]) != (row["verdict"], row["program"]):
                        diff.append(dict(panel=panel, suite=suite, id=i, method=arm, before=ref["verdict"],
                                         verdict=row["verdict"], winner=row["winner"], slots=row["slots"],
                                         saved=int(ref["paid"])-int(row["paid"]),
                                         first=ref["program"], program=row["program"]))
    write(out / "totals.tsv", [comparison(k,m,rows) for k,rows in accum.items() for m in methods])
    if "grid" in methods:
        write(out / "grid.tsv", [comparison(k,m,rows,"grid") for k,rows in accum.items() for m in methods])
    if diff:
        write(out / "changes.tsv", diff)


if __name__ == "__main__":
    p = ArgumentParser(description=__doc__)
    p.add_argument("out", type=Path)
    p.add_argument("--tree", type=Path)
    p.add_argument("--samples", type=Path)
    p.add_argument("--teachers", type=Path)
    p.add_argument("--jobs", type=int, default=4)
    p.add_argument("--shards", type=int, default=2)
    p.add_argument("--seed", type=int)
    p.add_argument("--methods", nargs="+", default=DEVELOP)
    o = p.parse_args()
    if o.tree:
        if o.seed:
            generate(o.samples, o.seed)
        study(o.out, o.tree.resolve(), o.samples.resolve(), o.teachers.resolve(),
              o.methods, o.jobs, o.shards)
    bundle(o.out, o.methods, o.shards)
