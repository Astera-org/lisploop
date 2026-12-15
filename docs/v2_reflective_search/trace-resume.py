"""Check interrupted training, observability, and solver switches before X5."""
from argparse import ArgumentParser
from pathlib import Path
from types import SimpleNamespace
import hashlib
import json
import re
import runpy
import subprocess
import sys
import tarfile

HERE = Path(__file__).resolve().parent
old = runpy.run_path(str(HERE / "rank-resume.py"))
plan = runpy.run_path(str(HERE / "observed.py"))
check = old["CHECK"]
ARMS = ["cold", "full", "select-inputs", "guarded-requirements", "no-requirements"]
SCHEDULE = {"one": [490], "two": [370, 490]}


def run(kernel, size):
    for name, steps in SCHEDULE.items():
        root = Path("gates/results") / name
        args = [sys.executable, "-I", "gates/x5.py", "--out", root, "--seed", "23873", "--heap", "18000",
                *plan["BASE"], "--at-cells", *map(str, plan["MARKS"])]
        for i, cap in enumerate(steps):
            opts = ["--steps", str(cap)]
            if i:
                opts.append("--resume")
                # The refused attempt must not advance, truncate, or rewrite the checkpoint.
                d = kernel / root
                def fingerprint():
                    return {p.name: hashlib.sha256(p.read_bytes()).digest() for p in d.iterdir() if p.is_file()}
                (d / "partial.sexp").write_bytes((d / "state.sexp").read_bytes())
                before = fingerprint()
                wrong = subprocess.run([*args, *opts], cwd=kernel, stderr=subprocess.PIPE)
                assert wrong.returncode and b"mismatch" in wrong.stderr and fingerprint() == before
            subprocess.run([*args, "--select-inputs", *opts], cwd=kernel, check=True)
        if name == "one":
            subprocess.run([sys.executable, "-I", "gates/x5-score.py", root, "--checkpoint", "state",
                            "--arms", *ARMS, "--limit", str(size), "--diagnostic", "--skip-ablations",
                            "--jobs", "2"], cwd=kernel, check=True)


def unrelated(row):
    return {k: v for k, v in row.items() if k not in {"seconds", "cpu", "allocated"} and not k.startswith("d-")}


def verify(kernel, size):
    sc = runpy.run_path(str(kernel / "gates/x5-summary.py"))
    train = sc["SCORING"]["TRAIN"]
    results = kernel / "gates/results"
    one, two = (results / x for x in SCHEDULE)
    raw = (one / "manifest.json").read_text()
    args = json.loads(raw)["settings"]
    expected, code = train["fingerprint"](SimpleNamespace(sbcl="sbcl", **args))
    assert raw == expected and args["select_inputs"] and args["transport"] and args["seed"] == 23873
    for name, schedule in SCHEDULE.items():
        place = results / name
        log = [json.loads(r) for r in (place / "process.jsonl").read_text().splitlines()]
        assert [r["steps"] for r in log] == schedule
        assert all(not r["status"] and r["resume"] == (i > 0) for i, r in enumerate(log))
        journal = (place / "events.sexp").read_bytes()
        assert len(journal) == train["verify_checkpoint"](place / "state.sexp")
        assert len(journal.splitlines()) == 490
        assert code.encode() in (place / "state.sexp").read_bytes()[:150]
    check["check"](one, two)
    marker = two / "partial.sexp"
    assert b" :steps 370 " in marker.read_bytes()
    assert len(journal[:train["verify_checkpoint"](marker)].splitlines()) == 370
    folder = one / "diagnostic/state"
    info = json.loads((folder / "score.json").read_bytes())
    assert info["training"] == code and info["state"] == old["X"]["sha"](one / "state.sexp")
    assert info["limit"] == size and info["diagnostic"] and info["arms"] == sorted(ARMS)
    for k, v in info["scorer"].items():
        assert v == old["X"]["sha"](kernel / "gates" / k)
    for arm in ["info", *ARMS]:
        sc["SCORING"]["verified_report"](folder / arm)
    jobs = sc["table"](folder / "info/jobs.tsv")
    assert len(jobs) == 490
    taskset = {}
    for arm in ARMS:
        cases = sc["table"](folder / arm / "tasks.tsv")
        assert len(cases) == size and all(int(r["search"]) <= 5_000_000 for r in cases)
        taskset[arm] = [unrelated(r) for r in cases]
        if "d-opened" in cases[0]:
            if arm == "no-requirements":
                assert all(not int(v) for r in cases for k, v in r.items() if k.startswith("d-"))
            if arm == "guarded-requirements":
                assert all(not int(r["d-selected"]) for r in cases)
    assert taskset["full"] == taskset["select-inputs"]
    if "d-opened" in jobs[0]:
        for name in ("d-opened", "d-selected", "d-hit", "d-reviewed", "d-paid"):
            count = sum(int(r[name]) for r in jobs)
            print(name, count)
            assert count > 0
    return code, taskset


def save(kernel, target):
    with tarfile.open(target, "x:xz", preset=6) as tar:
        base = kernel / "gates/results"
        for name in SCHEDULE:
            for p in sorted((base / name).rglob("*")):
                if p.is_file() and p.suffix in {".json", ".jsonl", ".tsv", ".sexp"}:
                    item = tarfile.TarInfo(p.relative_to(base).as_posix())
                    item.size = p.stat().st_size
                    with p.open("rb") as f:
                        tar.addfile(item, f)
    print("SHA256", old["X"]["sha"](target), target.name)


def main(o):
    if o.run:
        for tree, n in ((o.base, 4), (o.observed, 16)):
            run(tree.resolve(), n)
    a, before = verify(o.base, 4)
    b, after = verify(o.observed, 16)
    # The code digest changes when the extra journal fields are enabled.
    # Remove only the receipt, measurement fields and digest for comparison.
    meter = re.compile(rb" :requirements (?:nil|\((?:\(:[a-z-]+ \. [0-9]+\) ?)*\))")
    for path in ["one/events.sexp", "two/partial.sexp", "one/state.sexp"]:
        left, right = [check["canonicalized"](k / "gates/results" / path) for k in (o.base, o.observed)]
        assert left == [meter.sub(b"", line).replace(b.encode(), a.encode()) for line in right], path
    assert all(before[k] == after[k][:4] for k in ARMS)
    print("Complete journals, state, partial state and five validation prefixes agree")
    if o.pack:
        o.pack.mkdir(parents=True, exist_ok=True)
        for tag, k in (("typedSearch", o.base), ("observer", o.observed)):
            save(k, o.pack / (tag + ".tar.xz"))


if __name__ == "__main__":
    p = ArgumentParser(description=__doc__)
    p.add_argument("base", type=Path, help="typedSearch/v2")
    p.add_argument("observed", type=Path, help="observer/v2")
    p.add_argument("--run", action="store_true")
    p.add_argument("--pack", type=Path)
    main(p.parse_args())
