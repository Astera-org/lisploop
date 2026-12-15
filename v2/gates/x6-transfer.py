"""Run the fixed depth-two experiment, then replay all submissions for scoring."""

import argparse
from concurrent.futures import ThreadPoolExecutor
import csv
from hashlib import sha256
import json
from pathlib import Path
import subprocess
import sys

HERE = Path(__file__).resolve().parent
ARMS = ("primitives", "library", "equations", "short", "long")
PLACEMENTS = ("packed", "packedshort", "basis", "basisshort")
TRANSFER = ("raw", "basis", "basisshort", "vetted", "dense", "rebuild")
CONTROLS = tuple(f"{arm}-{seed}" for arm in ("uniform", "nearest") for seed in range(3001, 3033))


def run(folder, jobs, sbcl, arms, three):
    folder.mkdir(parents=True)
    data = folder / "inputs"
    learner = folder / "admission"
    generate = [sys.executable, "-I", HERE / "make-x6-transfer.py"]
    runner = [sbcl, "--noinform", "--dynamic-space-size", "6000", "--script", HERE / "x6.lisp", "--depth"]
    if three:
        subprocess.run([*generate, learner], check=True)
        with (learner / "select.log").open("w") as log:
            subprocess.run([*runner, "select", learner / "train.sexp", str(learner) + "/", learner / "score.sexp"],
                           check=True, stdout=log, stderr=subprocess.STDOUT)
    subprocess.run([*generate, data] + (["--three"] if three else []), check=True)
    with (folder / "SHA256SUMS").open("w") as out:
        for directory in ([learner, data] if three else [data]):
            for file in ("train.sexp", "score.sexp", "recipes.json"):
                p = directory / file
                print(sha256(p.read_bytes()).hexdigest(), " " + str(p.relative_to(folder)), file=out)

    def worker(arm, mode):
        dest = folder / arm
        if mode == "solve":
            dest.mkdir()
        options = arm.split("-") if mode == "solve" else [data / "score.sexp"]
        if options == ["vetted"]:
            options.append(learner / "chosen.sexp")
        cmd = [*runner, mode, data / "train.sexp", str(dest) + "/", *options]
        with (dest / (mode + ".log")).open("w") as log:
            subprocess.run(cmd, check=True, stdout=log, stderr=subprocess.STDOUT)

    with ThreadPoolExecutor(max_workers=jobs) as executor:
        for phase in ("solve", "judge"):
            workers = [executor.submit(worker, arm, phase) for arm in arms]
            for w in workers:
                w.result()


def summarize(folder, arms):
    recipes = json.loads((folder / "inputs" / "recipes.json").read_text())
    runs = {}
    for arm in arms:
        with (folder / arm / "table.tsv").open() as src:
            t = runs[arm] = list(csv.DictReader(src, delimiter="\t"))
        assert len(t) == len(recipes)
        for i, r in enumerate(t):
            assert i == int(r["id"]) == recipes[i]["id"]
            assert int(r["search"]) <= 1_000_000
            assert int(r["search"]) + int(r["verify"]) == int(r["total"])
            assert r["verdict"] in ("miss", "sound", "wrong")
            assert (r["status"] == "solved") == (r["verdict"] != "miss")
            assert arm not in ARMS[:3] or not r["uses"]
        assert (folder / arm / "solve.log").read_text().rstrip().endswith("X6 passed")

    def signatures(arm):
        return [line.split(" :program ")[0] for line in (folder / arm / "entries.sexp").read_text().splitlines()]

    for arm in arms:
        if arm.removeprefix("basis") in CONTROLS:
            assert signatures(arm) == signatures("short")
    ref = runs["library"]
    whole = {k for k, r in enumerate(runs["equations"]) if int(r["whole"])}
    groups = {"all": [], "whole": [], "other": []}
    for i, rec in enumerate(recipes):
        groups["all"].append(i)
        groups["whole" if i in whole else "other"].append(i)
        groups.setdefault(f'{rec["family"]}-{rec["operations"]}', []).append(i)

    def sound(i, arm):
        return runs[arm][i]["verdict"] == "sound"

    with (folder / "summary.tsv").open("w") as out:
        dst = csv.writer(out, delimiter="\t", lineterminator="\n")
        dst.writerow("group arm n sound wrong miss search verify total judge cpu common gains losses "
                     "ref_common_cells arm_common_cells named nested gain_named".split())
        for key, ids in groups.items():
            a = {i for i in ids if sound(i, "library")}
            for arm, run in runs.items():
                b = {i for i in ids if sound(i, arm)}
                named = {i for i in b if run[i]["uses"]}
                shared = a & b
                dst.writerow([key, arm, len(ids), len(b),
                              *(sum(run[i]["verdict"] == label for i in ids) for label in ("wrong", "miss")),
                              *(sum(int(run[i][f]) for i in ids) for f in ("search", "verify", "total", "judge")),
                              round(sum(float(run[i]["cpu"]) for i in ids), 6),
                              len(shared), len(b - a), len(a - b),
                              *(sum(int(t[i]["total"]) for i in shared) for t in (ref, run)),
                              len(named), sum(int(run[i]["nested"]) for i in b), len(named - a)])
    print("\n".join((folder / "summary.tsv").read_text().splitlines()[:16]))


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("folder", type=Path)
    cli.add_argument("--sbcl", default="sbcl")
    cli.add_argument("--jobs", type=int, default=3)
    cli.add_argument("--controls", action="store_true", help="Include the 64 matched selection controls")
    cli.add_argument("--placements", action="store_true", help="Try the same names only in the witness grammar")
    cli.add_argument("--three", action="store_true", help="Vet on two inputs and transfer to three")
    cli.add_argument("--report", action="store_true", help="Re-summarize existing decisions only")
    opts = cli.parse_args()
    base = opts.folder.resolve()
    if opts.three and opts.placements:
        cli.error("--three includes its own placement controls")
    conditions = ARMS + (TRANSFER if opts.three else PLACEMENTS if opts.placements else ())
    if opts.controls:
        conditions += tuple(("basis" if opts.three else "") + s for s in CONTROLS)
    if not opts.report:
        run(base, opts.jobs, opts.sbcl, conditions, opts.three)
    summarize(base, conditions)
