"""Verify and report a completed X5 run at fixed checkpoint boundaries.

Run from the root of the restored source tree with --kernel v2.
The input is one agenda directory including score/h01 ... score/h10.
The optional archive includes exact journal bytes and raw task records,
so statistics and interventions can both be rerun. It contains no tasks.
"""

import argparse
import csv
import hashlib
import json
from pathlib import Path
import runpy
import subprocess
import tarfile
from types import SimpleNamespace

HERE = Path(__file__).resolve().parent
D = "deployed", "general", "witness", "archive"


def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()


def save(path, rows):
    with path.open("w") as f:
        fields = list(dict.fromkeys(k for r in rows for k in r))
        writer = csv.DictWriter(f, fieldnames=fields, delimiter="\t", lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)


def provenance(dataset, out, kernel, checkpoint, report):
    d = out / (checkpoint + "-dictionary.tsv")
    with d.open("w") as f:
        subprocess.run(["sbcl", "--noinform", "--dynamic-space-size", "6000",
                        "--script", str(HERE / "dictionary.lisp"), str(dataset / (checkpoint + ".sexp"))],
                       check=True, stdout=f, cwd=kernel)
    with d.open() as f:
        rows = list(csv.DictReader(f, delimiter="\t"))
    with (dataset / "score" / checkpoint / "info/entries.tsv").open() as f:
        entries = list(csv.DictReader(f, delimiter="\t"))
    with (dataset / "score" / checkpoint / "info/jobs.tsv").open() as f:
        jobs = list(csv.DictReader(f, delimiter="\t"))
    totals = []
    for scope in D:
        chosen = [row for row in rows if row["scope"] == scope]
        field = "active" if scope == "deployed" else scope
        wanted = [r["name"] for r in entries if field == "archive" or int(r[field])]
        if [row["name"] for row in chosen] != wanted:
            raise ValueError(f"Missing names in {scope}")
        for r in chosen:
            event = jobs[int(r["step"]) - 1]
            if event["kind"] != r["job"] or (
                    r["job"] == "solve" and (r["name"], r["regime"], r["winner"]) !=
                    (event["learned"], event["regime"], event["winner"])):
                raise ValueError(f"Entry birth mismatch {r}")
        def total(group, key="bits"):
            return sum(int(row[key]) for row in group)
        groups = {"all": chosen}
        for r in chosen:
            name = r["winner"] if r["job"] == "solve" else r["job"]
            groups.setdefault(name, []).append(r)
        for kind, group in groups.items():
            solution = [r for r in group if r["job"] == "solve"]
            totals.append(dict(checkpoint=checkpoint, scope=scope, origin=kind,
                               definitions=len(group), bits=total(group),
                               header=total(group, "signature"), body=total(group, "body"),
                               direct=len(solution), direct_bits=total(solution),
                               direct_independent_bits=total(r for r in solution if not int(r["derived-dependency"])),
                               plain_leaf_bits=total(r for r in group if int(r["plain-leaf"])),
                               catalog_bits=total(r for r in solution if int(r["catalog"]))))
    report.extend(totals)


def check_score(run, key, code, tools):
    scoring, train = tools["SCORING"], tools["SCORING"]["TRAIN"]
    step = run / (key + ".sexp")
    here = run / "score" / key
    req = json.loads((here / "score.json").read_text())
    end = train["verify_checkpoint"](step)
    if (key != req["checkpoint"] or req["journal_bytes"] != end or req["diagnostic"] or req["limit"]
            or req["training"] != code or sha(step) != req["state"] or req["budget"] != 5000000
            or any(sha(scoring["GATES"] / p) != v for p, v in req["scorer"].items())
            or any(sha(scoring["DATA"] / p) != v for p, v in req["inputs"].items())):
        raise ValueError(f"Inputs changed for {key}")
    scoring["verified_report"](here / "info")
    arm = here / "full"
    rep = scoring["verified_report"](arm)
    rows = tools["table"](arm / "tasks.tsv")
    by_id = {r["task"]: r for r in rows}
    size = req.get("expressions", 240)
    keys = {f"{s}-{i:05d}" for s in ("transfer", "shift") for i in range(size)}
    if (set(by_id) != keys or len(rows) != len(keys) or rep["tasks"] != len(keys)
            or any(int(r["search"]) > req["budget"] for r in rows)):
        raise ValueError(f"Incomplete score {key}")
    return here, by_id, req


def report(run, out, kernel, hours, cross=False, observed=False, integrated=False, specialized=False):
    tools = runpy.run_path(str(kernel / "gates/x5-summary.py"))
    sc = tools["SCORING"]
    raw = (run / "manifest.json").read_text()
    params = json.loads(raw)["settings"]
    fresh, code = sc["TRAIN"]["fingerprint"](SimpleNamespace(sbcl="sbcl", **params))
    if raw != fresh:
        raise ValueError("Frozen source and training inputs do not match")
    curve, by_kind = [], []
    for time in range(1, hours + 1):
        key = f"h{time:02d}"
        here, full, spec = check_score(run, key, code, tools)
        if spec.get("expressions", 240) != (144 if specialized else (128 if integrated else 240)):
            raise ValueError("Incorrect population size for this study")
        if time in (1, 10):
            mandatory = set(sc["ARMS"]) | ({"no-order", "no-degree"} if params["transport"] else set())
            if params.get("packed"):
                mandatory.add("rebuild")
            if params.get("relations"):
                mandatory.add("no-relations")
            elif cross:
                mandatory.add("relations")
            if observed:
                mandatory.add("guarded-requirements")
                mandatory.add("no-requirements" if params["select_inputs"] else "select-inputs")
            if integrated:
                mandatory.update(("no-requirements", "guarded-requirements", "same-trace"))
                mandatory.add("no-calls" if params["open_calls"] else "open-calls")
                if "required_answers" in params:
                    swap = "required-first" if params["required_answers"] == "off" else "required-off"
                    mandatory.update((swap, "no-contexts"))
                if specialized:
                    swap = "required-dependent" if params["required_answers"] == "first" else "required-first"
                    mandatory.update((swap, "no-productions"))
            if not spec["ablations"] or set(spec["arms"]) != mandatory:
                raise ValueError("A mandatory control is missing")
            old = run / "score/h01" if time == 10 else None
            tools["summarize"](here, old, out / key, sc["DATA"] / "index.json")
            provenance(run, out, kernel, key, by_kind)
        if time == 1:
            cold = {r["task"]: r for r in tools["table"](here / "cold/tasks.tsv")}
            first, inputs = full, spec["inputs"]
        if sorted(full) != sorted(cold) or inputs != spec["inputs"]:
            raise ValueError("Changed workload")
        jobs = tools["table"](here / "info/jobs.tsv")
        last = jobs[-1]
        wall = tools["real"](last["wall"])
        if not (3600 * time <= wall and tools["real"](jobs[-2]["wall"]) < 3600 * time
                and int(last["total"]) == tools["total"](jobs, "cells")):
            raise ValueError("Cost or checkpoint boundary mismatch")
        summary = tools["pair"](cold, full, sorted(cold))
        relative = tools["pair"](first, full, sorted(cold))
        cols = ("checked", "wrong", "gains", "losses", "search", "verification", "paid", "net_saved",
                "common_ratio", "cpu", "seconds")
        curve.append(dict(hour=time, seconds_training=wall, jobs=len(jobs), training=last["total"],
                          archived=last["definitions"], active=last["active"], roots=last["solved"],
                          **{k: summary[k] for k in cols},
                          **{"since_h01_" + k: relative[k] for k in ("net_saved", "gains", "losses", "common_ratio")}))
    save(out / "trajectory.tsv", curve)
    save(out / "provenance.tsv", by_kind)


def pack(run, dest, checkpoints=None, training_only=False):
    # Keep the source state for exact replay, plus the underlying per-task
    # measurements. Rebuild all derived tables from those records.
    with tarfile.open(dest, "x:xz", preset=6) as tar:
        files = [run / f for f in ("manifest.json", "process.jsonl", "events.sexp")]
        checkpoints = checkpoints or [f"h{i:02d}" for i in range(1, 11)]
        files += [run / (key + ".sexp") for key in checkpoints]
        for key in (() if training_only else checkpoints):
            p = run / "score" / key
            files += [p / "score.json", p / "totals.json"]
            for arm in sorted((p / "info", *(p / r["arm"] for r in json.loads((p / "totals.json").read_text())))):
                files.extend(sorted(x for x in arm.iterdir() if x.suffix in {".sexp", ".tsv", ".json"}))
        for src in files:
            meta = tarfile.TarInfo(src.relative_to(run).as_posix())
            meta.size = src.stat().st_size
            with src.open("rb") as f:
                tar.addfile(meta, f)
    print(f"SHA256 {sha(dest)}  {dest}")


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("run", type=Path)
    cli.add_argument("out", type=Path)
    cli.add_argument("--kernel", type=Path, default=Path("v2"))
    cli.add_argument("--hours", type=int, default=10, choices=range(1, 11))
    cli.add_argument("--pack", type=Path)
    cli.add_argument("--cross", action="store_true", help="Require the relation switch at both endpoints")
    cli.add_argument("--observed", action="store_true", help="Require the trace controls at both endpoints")
    cli.add_argument("--integrated", action="store_true", help="Check the new paired population and open calls")
    cli.add_argument("--specialized", action="store_true", help="Check the 144 ground expression pairs and syntax controls")
    a = cli.parse_args()
    if a.specialized:
        a.integrated = True
    if a.pack and a.hours != 10:
        cli.error("Pack only a complete run")
    a.out.mkdir(parents=True, exist_ok=False)
    report(a.run.resolve(), a.out.resolve(), a.kernel.resolve(), a.hours, a.cross, a.observed, a.integrated, a.specialized)
    if a.pack:
        keys = [f"h{i:02d}" for i in range(1, 11)]
        if a.cross or a.observed or a.integrated:
            marks = runpy.run_path(str(HERE / "replica.py"))["MARKS"]
            for n in marks:
                if (a.run / f"c{n}.sexp").exists():
                    keys.append(f"c{n}")
        pack(a.run.resolve(), a.pack, keys)
