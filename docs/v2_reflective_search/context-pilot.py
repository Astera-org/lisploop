"""Restart a seven-hundred-job X5 pilot, or verify the saved receipts independently."""
from argparse import ArgumentParser
from hashlib import sha256
from pathlib import Path
import json
import re
import runpy
import subprocess
import sys
import tarfile
from types import SimpleNamespace

ROOT = Path(__file__).resolve().parent
BASE = runpy.run_path(str(ROOT / "consequence.py"))["VARIANTS"]["b"]
CONTROLS = "full cold no-calls no-contexts required-off required-reject required-first required-all".split()
LENGTHS = dict(pilot=[260, 710], continuous=[710])


def run(kernel):
    def call(script, *args):
        subprocess.run([sys.executable, "-I", "gates/" + script + ".py", *map(str, args)],
                       cwd=kernel, check=True)

    for tag, lengths in LENGTHS.items():
        path = f"gates/results/{tag}"
        for i, steps in enumerate(lengths):
            call("x5", "--out", path, *BASE, "--seed", 31981, "--panel", 6, "--trial", 150000,
                 "--steps", steps, *(["--resume"] if i else []))
    call("x5-score", "gates/results/pilot", "--checkpoint", "state", "--jobs", 2,
         "--diagnostic", "--limit", 12, "--expressions", 128, "--arms", *CONTROLS)


def compare(kernel, destination):
    base = kernel / "gates/results"
    tool = runpy.run_path(str(kernel / "gates/x5-summary.py"))
    scorer = tool["SCORING"]
    ref = base / "pilot"
    results = ref / "diagnostic/state"
    opts = SimpleNamespace(run=ref, sbcl="sbcl", state=ref/"state.sexp", checkpoint="state",
                           budget=5000000, limit=12, diagnostic=True, arms=CONTROLS,
                           expressions=128, skip_ablations=False, out=results, resume=True)
    scorer["configure"](opts)
    manifest, entries, arms, _ = tool["load_score"](results)
    assert manifest["settings"] == dict(
        seed=31981, panel=6, batch=24, trial=150000, budget=5000000, staged=False,
        transport=True, packed=True, split=True, joint=False, nominate_uses=False,
        acquisition="roots", admission="probe-unseen", confirm_model=False,
        sections="off", relations=False, rank_retries=False, select_inputs=True,
        open_calls=True, infer_callbacks=True, required_answers="first", nominate_contexts=True)
    assert len(arms["full"]) == 12 and arms["full"].keys() == arms["required-first"].keys()
    measures = ("seconds", "cpu", "allocated")
    for key, a in arms["full"].items():
        b = arms["required-first"][key]
        assert a.keys() == b.keys() and all(a[s] == b[s] for s in a if s not in measures)
    # Compare the complete serialized state and journal. Ignore only numbers
    # for elapsed real/CPU time and transient allocator information.
    tokens = re.compile(rb":(?:cpu|wall|new-time|allocated|dynamic) [-+0-9.ed]+(?=[ )])")
    pairs = []
    for tag, lengths in LENGTHS.items():
        path = base / tag
        assert (path / "manifest.json").read_bytes() == (ref / "manifest.json").read_bytes()
        runs = list(map(json.loads, (path / "process.jsonl").read_text().splitlines()))
        assert [p["steps"] for p in runs] == lengths
        assert all(p["status"] == 0 and p["resume"] == bool(i) for i,p in enumerate(runs))
        prefix = scorer["TRAIN"]["verify_checkpoint"](path / "state.sexp")
        journal = (path / "events.sexp").read_bytes()
        assert len(journal) == prefix and len(journal.splitlines()) == lengths[-1]
        state = (path / "state.sexp").read_bytes().split(b"\n; sha256 ")[0]
        pairs.append(tuple(tokens.sub(lambda m: m[0].split()[0], s) for s in (journal, state)))
    assert pairs[0] == pairs[1]
    jobs = tool["table"](results / "info/jobs.tsv")
    assert [int(j["step"]) for j in jobs] == list(range(1, 711))
    assert tool["total"](jobs, "cells") == int(jobs[-1]["total"])
    assert len(entries) == int(jobs[-1]["definitions"])
    count = sum(1 for r in entries if r["kind"] == "context")
    assert tool["total"](jobs, "context-new") == count > 0
    assert all(0 <= int(j["p-paid"]) <= int(j["c-paid"]) <= int(j["cells"]) for j in jobs)
    row = dict(jobs=len(jobs), cells=jobs[-1]["total"], solutions=jobs[-1]["solved"],
               archive=len(entries), active=jobs[-1]["active"], contexts=count,
               deployed_contexts=sum(int(r["active"]) for r in entries if r["kind"]=="context"),
               calls=tool["total"](jobs, "c-paid"), proofs=tool["total"](jobs, "p-paid"),
               conflicts=tool["total"](jobs, "p-conflict"), entered=tool["total"](jobs, "p-entered"),
               journal=sha256(pairs[0][0]).hexdigest(), state=sha256(pairs[0][1]).hexdigest())
    tool["save"](destination, "restart", [row])
    tool["save"](destination, "service", [
        dict(arm=arm, checked=sum(r["verdict"] == "checked" for r in rows.values()),
             wrong=sum(r["verdict"] == "wrong" for r in rows.values()),
             paid=sum(tool["paid"](r) for r in rows.values()))
        for arm, rows in sorted(arms.items())])
    print(row)


def pack(source, archive):
    with tarfile.open(archive, "x:xz") as tar:
        for tag in LENGTHS:
            for file in sorted((source / tag).rglob("*")):
                path = file.relative_to(source)
                if (file.is_file() and file.suffix in {".json", ".jsonl", ".tsv", ".sexp"}
                        and "summary" not in path.parts):
                    info = tarfile.TarInfo(path.as_posix())
                    info.size = file.stat().st_size
                    with file.open("rb") as f:
                        tar.addfile(info, f)


if __name__ == "__main__":
    p = ArgumentParser(description=__doc__)
    p.add_argument("kernel", type=Path, help="restored v2 directory")
    p.add_argument("out", type=Path, help="fresh directory for output")
    how = p.add_mutually_exclusive_group()
    how.add_argument("--read", type=Path, help="extract saved results into a fresh kernel tree")
    how.add_argument("--run", action="store_true", help="repeat training and diagnostic scoring")
    p.add_argument("--pack", action="store_true", help="include compressed raw receipts")
    o = p.parse_args()
    if o.read:
        target = o.kernel / "gates/results"
        if any((target / k).exists() for k in LENGTHS):
            raise ValueError("Use a freshly restored kernel")
        with tarfile.open(o.read, "r:xz") as bundle:
            if not all(f.isfile() and Path(f.name).parts[0] in LENGTHS for f in bundle):
                raise ValueError("Unexpected archive contents")
            bundle.extractall(target, filter="data")
    if o.run:
        run(o.kernel)
    o.out.mkdir(parents=True)
    compare(o.kernel, o.out)
    if o.pack:
        pack(o.kernel / "gates/results", o.out / "pilot.tar.xz")

