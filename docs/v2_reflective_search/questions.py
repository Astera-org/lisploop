"""Prepare fresh tasks. Only isolated invocations of the reference VM can label requests."""

import argparse
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
import csv
import hashlib
import json
from pathlib import Path
import random
import runpy
import subprocess
import tarfile

HERE = Path(__file__).resolve().parent
REF = runpy.run_path(str(HERE / "reference.py"))["program"]
SEEDS = tuple(range(7001, 7017))


def prior(root):
    with tarfile.open(root / "triple" / "decisions.tar.xz") as f:
        return (json.load(f.extractfile("inputs/recipes.json")),
                f.extractfile("vetted/entries.sexp").read())


def extend(g, existing):
    rng = random.Random(2026121371)
    records = [dict(**r, block="known") for r in existing]
    for mixed in (False, True):
        probe = g["design"](rng, mixed, "probe", True)
        orders = list(g["permutations_of_rows"](probe, mixed))

        def signature(tree):
            vals = tuple(g["ref"](tree, row) for row in probe)
            return vals, min(tuple(vals[i] for i in order) for order in orders)

        seen = {signature(r["tree"])[1] for r in existing if (r["family"] != "unary") == mixed}
        for scalar, levels in enumerate(g["grammar"](mixed, 5, True)):
            for size, terms in enumerate(levels[4:], 4):
                rng.shuffle(terms)
                count = 0
                for tree in terms:
                    values, key = signature(tree)
                    if key in seen or not all(g["depends"](probe, values, i) for i in range(3)):
                        continue
                    seen.add(key)
                    family = "unary" if not mixed else "scalar" if scalar else "sequence"
                    records.append(dict(block="new", id=len(records), family=family, operations=size, tree=tree))
                    count += 1
                    if count == 32:
                        break
    return records


def inputs(g, recipes, seed, place, phase):
    path = place / (phase + ".sexp")
    # Independent deterministic draws. The test file need not be created
    # until after the solver has submitted its final choices.
    rng = random.Random(seed + (0 if phase == "train" else 1_000_000))
    with path.open("w") as out:
        for rec in recipes:
            mixed = rec["family"] != "unary"
            rows = g["design"](rng, mixed, phase, True)
            out.write(g["problem"](rec["id"], mixed, rec["family"] == "scalar", rec["tree"], rows))
    return hashlib.sha256(path.read_bytes()).hexdigest()


def experiment(opts):
    folder = opts.out.resolve()
    folder.mkdir(parents=True)
    kernel = opts.kernel.resolve()
    g = runpy.run_path(str(kernel / "gates" / "make-x6-transfer.py"))
    old, library = prior(opts.results)
    tasks = extend(g, old)
    print(Counter((r["block"], r["family"], r["operations"]) for r in tasks), flush=True)
    (folder / "recipes.json").write_text(json.dumps(tasks, indent=2) + "\n")
    (folder / "entries.sexp").write_bytes(library)
    (folder / "references.sexp").write_text("".join(
        f'({i} {REF(rec["tree"])})\n' for i, rec in enumerate(tasks)))

    def run(seed):
        place = folder / str(seed)
        place.mkdir()
        train = inputs(g, tasks, seed, place, "train")
        for phase in ("choose", "label", "revise", "score"):
            if phase == "score":
                held = inputs(g, tasks, seed, place, "score")
            data = "references.sexp" if phase == "label" else "entries.sexp"
            with (place / (phase + ".log")).open("w") as log:
                subprocess.run(["sbcl", "--noinform", "--dynamic-space-size", "6500", "--script",
                                HERE / "questions.lisp", phase, str(place) + "/", folder / data],
                               cwd=kernel, check=True, stdout=log, stderr=subprocess.STDOUT)
        (place / "SHA256SUMS").write_text(f"{train}  train.sexp\n{held}  score.sexp\n")
        print(seed, "complete", flush=True)

    with ThreadPoolExecutor(max_workers=opts.jobs) as workers:
        list(workers.map(run, SEEDS))
    if opts.pack:
        with tarfile.open(opts.pack, "x:xz") as f:
            for p in sorted(folder.rglob("*")):
                if p.is_file() and p.name not in ("train.sexp", "score.sexp"):
                    f.add(p, arcname=str(p.relative_to(folder)))


def summarize(path, table):
    with tarfile.open(path) as f:
        tasks = json.load(f.extractfile("recipes.json"))
        raw = []
        for seed in SEEDS:
            rows = list(csv.DictReader(f.extractfile(f"{seed}/table.tsv").read().decode().splitlines(),
                                       delimiter="\t"))
            assert 4 * len(tasks) == len(rows)
            for i, rec in enumerate(tasks):
                curr = rows[4*i:4*i+4]
                assert [r["arm"] for r in curr] == ["plain", "abstain", "fixed", "adaptive"]
                for r in curr:
                    assert int(r["id"]) == rec["id"] == i
                    r.update(seed=seed, block=rec["block"], previous=curr[0]["verdict"])
                    r["cost"] = sum(int(r[k]) for k in ("search", "selection", "oracle", "prediction", "retry"))
                    assert 0 <= r["cost"] <= 1_000_000
                    if r["response"] in ("skip", "agree", "unavailable", "budget"):
                        assert r["program"] == curr[0]["program"]
                        assert r["verdict"] == r["previous"]
                    if r["response"] == "withheld":
                        assert r["decision"] == "rival" and r["arm"] == "abstain"
                    raw.append(r)
    with table.open("w") as out:
        dst = csv.writer(out, delimiter="\t", lineterminator="\n")
        dst.writerow("block seed method n sound wrong asked refuted revised gained lost prevented added_errors "
                     "inconclusive search selection oracle prediction retry verification total judge".split())
        for block in ("known", "new"):
            for seed in ("all", *SEEDS):
                for arm in ("plain", "abstain", "fixed", "adaptive"):
                    data = [r for r in raw if r["block"] == block and r["arm"] == arm
                            and seed in ("all", r["seed"])]
                    def changes(label):
                        return sum(r["verdict"] == label != r["previous"] for r in data)
                    def lost(label):
                        return sum(r["previous"] == label != r["verdict"] for r in data)
                    def total(k):
                        return sum(int(r[k]) for r in data)
                    dst.writerow([block, seed, arm, len(data),
                                  *(sum(r["verdict"] == label for r in data) for label in ("sound", "wrong")),
                                  total("asked"), sum(r["response"] in ("refuted", "revised") for r in data),
                                  sum(r["response"] == "revised" for r in data),
                                  changes("sound"), lost("sound"), lost("wrong"), changes("wrong"),
                                  sum(r["response"] in ("budget", "unavailable") for r in data),
                                  *(total(k) for k in ("search", "selection", "oracle", "prediction", "retry", "verify")),
                                  total("cost") + total("verify"), total("judge")])


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("out", type=Path, help="Fresh directory for the experiment or TSV table for --report")
    cli.add_argument("--kernel", type=Path, default=Path("v2"))
    cli.add_argument("--jobs", type=int, default=6)
    cli.add_argument("--results", type=Path, default=HERE / "results")
    cli.add_argument("--pack", type=Path)
    cli.add_argument("--report", type=Path, help="Read a packed archive and write the comparison")
    args = cli.parse_args()
    if args.report:
        summarize(args.report, args.out)
    else:
        experiment(args)
