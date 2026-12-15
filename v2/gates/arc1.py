"""Explore the 400 ARC-AGI-1 training tasks as nested integer sequences.

Run from v2. Pass the path to the local training/ folder. The kernel
gets demonstration pairs only. No expert DSL, rules or hand solutions.
Test inputs and outputs are encoded after every search process exits.
"""

import argparse
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
import csv
import hashlib
import json
from pathlib import Path
import subprocess
import time

ROOT = Path(__file__).resolve().parents[1]


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def grid(data):
    if not (isinstance(data, list) and 1 <= len(data) <= 30
            and 1 <= len(data[0]) <= 30
            and all(isinstance(r, list) and len(r) == len(data[0]) for r in data)
            and all(type(v) is int and 0 <= v <= 9 for r in data for v in r)):
        raise ValueError("Expected rectangular ARC grid of colors 0 through 9")
    return "(" + " ".join("(" + " ".join(map(str, r)) + ")" for r in data) + ")"


def encode(paths, ids, field, target, digests):
    with target.open("x") as f:
        for i in ids:
            path = paths[i]
            if sha(path) != digests[path.name]:
                raise ValueError(f"Changed input {path}")
            pairs = json.loads(path.read_text())[field]
            if not pairs:
                raise ValueError("Empty sample")
            data = " ".join(f'(({grid(r["input"])}) {grid(r["output"])})' for r in pairs)
            f.write(f"({i} ({data}))\n")


def run_stage(opts, paths, group, digests, stage):
    tag = opts.out / f"worker-{group}"
    given, output = tag.with_suffix(".given"), tag.with_suffix(".answers")
    ids = range(group, len(paths), opts.jobs)
    if stage == "solve":
        encode(paths, ids, "train", given, digests)
        args = [opts.arm, str(opts.budget)]
    else:
        tests = tag.with_suffix(".checks")
        encode(paths, ids, "test", tests, digests)
        args = [tests, tag.with_suffix(".tsv")]
    command = [opts.sbcl, "--noinform", "--dynamic-space-size", "7000",
               "--script", "gates/arc1.lisp", stage, given, output, *args]
    with tag.with_suffix(f".{stage}.log").open("x") as log:
        res = subprocess.run(command, stdout=log, stderr=subprocess.STDOUT, cwd=ROOT)
    if res.returncode:
        raise RuntimeError(f"Worker {group} failed, inspect {tag}.{stage}.log")


def merge(opts, paths):
    rows = []
    for i in range(opts.jobs):
        with (opts.out / f"worker-{i}.tsv").open() as f:
            rows.extend(csv.DictReader(f, delimiter="\t"))
    rows.sort(key=lambda r: int(r["index"]))
    if [int(r["index"]) for r in rows] != list(range(len(paths))):
        raise ValueError("Missing or repeated task")
    for path, row in zip(paths, rows):
        row["file"] = path.name
    with (opts.out / "tasks.tsv").open("x") as f:
        writer = csv.DictWriter(f, rows[0].keys(), delimiter="\t", lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)
    return dict(n=len(rows), counts=Counter(r["verdict"] for r in rows),
                winners=Counter(r["winner"] for r in rows if r["verdict"] == "sound"),
                search=sum(int(r["search"]) for r in rows), charged=sum(int(r["charged"]) for r in rows),
                judge=sum(int(r["judge"]) for r in rows),
                cpu=sum(float(r["cpu"].replace("d", "e")) for r in rows),
                sha256=sha(opts.out / "tasks.tsv"))


def code():
    sources = list(ROOT.glob("*.lisp")) + [ROOT / "gates" / file
                                        for file in ("common.lisp", "arc1.lisp", "arc1.py")]
    return {str(p.relative_to(ROOT)): sha(p) for p in sources}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--source", required=True, type=Path, help="ARC-AGI-1 training folder")
    p.add_argument("--out", required=True, type=Path)
    p.add_argument("--split", choices=("develop", "reserve"), default="develop")
    p.add_argument("--arm", choices=("cold", "product", "prefix", "pullback",
                       "factor", "factor-single", "factor-direct", "factor-scan",
                       "factor-coupled", "cold-rect", "pullback-rect", "factor-rect",
                       "factor-coupled-rect","position-rect","position-single-rect","position-direct-rect"), default="cold")
    p.add_argument("--budget", type=int, default=20000000)
    p.add_argument("--jobs", type=int, default=8)
    p.add_argument("--limit", type=int, default=200)
    p.add_argument("--sbcl", default="sbcl")
    opts = p.parse_args()
    if not 1 <= opts.limit <= 200 or min(opts.jobs, opts.budget) < 1:
        p.error("Need 1 to 200 tasks and positive jobs and budget")
    source = sorted(opts.source.glob("*.json"), key=lambda path: hashlib.sha256(path.name.encode()).digest())
    if len(source) != 400 or not all(path.is_file() for path in source):
        p.error("Expected 400 training files")
    start = 0 if opts.split == "develop" else 200
    paths = source[start:start + opts.limit]
    opts.out = opts.out.resolve()
    opts.out.mkdir(parents=True)
    opts.jobs = min(opts.jobs, len(paths))
    digests = {p.name: sha(p) for p in paths}
    initial = code()
    manifest = dict(source=digests, code=initial, arm=opts.arm, budget=opts.budget, split=opts.split,
                    sbcl=subprocess.check_output([opts.sbcl, "--version"], text=True).strip())
    (opts.out / "manifest.json").write_text(json.dumps(manifest, indent=2, sort_keys=True) + "\n")
    t0 = time.monotonic()
    with ThreadPoolExecutor(max_workers=opts.jobs) as pool:
        for stage in ("solve", "check"):
            futures = [pool.submit(run_stage, opts, paths, i, digests, stage) for i in range(opts.jobs)]
            for job in futures:
                job.result()
            if code() != initial:
                raise ValueError(f"Code changed during {stage}")
            print(f"{stage} complete after {time.monotonic() - t0:.1f}s", flush=True)
    summary = merge(opts, paths)
    summary["wall"] = time.monotonic() - t0
    (opts.out / "summary.json").write_text(json.dumps(summary, indent=2, sort_keys=True) + "\n")
    print(summary)


if __name__ == "__main__":
    main()
