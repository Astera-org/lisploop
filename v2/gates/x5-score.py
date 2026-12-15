"""Price a frozen X5 model. Run from v2 after make x5-tasks.

    python3 -I gates/x5-score.py gates/results/x5/s1 --checkpoint h01 --jobs 8
    python3 -I gates/x5-score.py gates/results/x5/s1 --checkpoint h10 --jobs 8

By default all controls and every reverse dependency ablation run. The
diagnostic flag restricts scoring to validation, including the info step.
"""

import argparse
from concurrent.futures import ThreadPoolExecutor, as_completed
import csv
import fcntl
import hashlib
import json
from pathlib import Path
import re
import runpy
from types import SimpleNamespace
import subprocess
import time

TRAIN = runpy.run_path(str(Path(__file__).with_name("x5.py")))
ROOT, DATA, GATES = (TRAIN[key] for key in ("ROOT", "DATA", "GATES"))
ARMS = ("cold", "empty", "replay", "policy", "general", "witness", "flat", "library", "dense",
        "no-conflicts", "no-policy", "no-theory", "no-guards", "no-words", "full")


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def write_identity(out, obj, resume):
    path = out / "score.json"
    raw = json.dumps(obj, sort_keys=True, indent=2) + "\n"
    if path.exists():
        if not resume or raw != path.read_text():
            raise SystemExit(f"Already scored or configuration differs in {out}")
    else:
        path.write_text(raw)


def expected_tasks(o):
    """Names are assigned by the generator, before training or scoring."""
    if o.diagnostic:
        groups, size = ("validation",), 192
    else:
        groups, size = ("transfer", "shift"), o.expressions
    n = min(size, o.limit) if o.limit else size
    return {f"{group}-{k:05d}" for group in groups for k in range(n)}


def configure(o):
    raw = (o.run / "manifest.json").read_text()
    settings = json.loads(raw)["settings"]
    if set(settings) != set(TRAIN["SETTINGS"]):
        raise SystemExit("Use the frozen training kernel and inputs for this checkpoint")
    fresh, identity = TRAIN["fingerprint"](SimpleNamespace(sbcl=o.sbcl, **settings))
    if raw != fresh:
        raise SystemExit("Use the frozen training kernel and inputs for this checkpoint")
    offset = TRAIN["verify_checkpoint"](o.state)
    checks = {path: digest for digest, path in
              (line.split() for line in (DATA / "SHA256SUMS").read_text().splitlines())}
    if o.diagnostic:
        checks = {"validation.sexp": checks["validation.sexp"]}
    elif not {"retention.sexp", "transfer.sexp", "shift.sexp", "index.json"} <= set(checks):
        raise SystemExit("Incomplete X5 scoring inputs. Run make x5-tasks.")
    if any(sha(DATA / path) != digest for path, digest in checks.items()):
        raise SystemExit("Unexpected change to task data")
    if not o.diagnostic:
        index = json.loads((DATA / "index.json").read_text())
        for group in ("transfer", "shift"):
            if {k for k in index if k.startswith(group + "-")} != {
                    f"{group}-{i:05d}" for i in range(o.expressions)}:
                raise SystemExit("Incorrect number or labels of transfer expressions")
        if any(index[f"transfer-{i:05d}"] != index[f"shift-{i:05d}"] for i in range(o.expressions)):
            raise SystemExit("Incorrect pairing of extrapolation tasks")
    other = ["x5-score.py", "x5-score.lisp", "x5-account.lisp"]
    if not o.diagnostic:
        other += ["library.sexp", "results/tasks/library-supply.sexp"]
    info = dict(training=identity, settings=settings, state=sha(o.state), checkpoint=o.checkpoint,
                budget=o.budget, limit=o.limit, diagnostic=o.diagnostic, journal_bytes=offset,
                arms=sorted(o.arms), ablations=not o.skip_ablations, expressions=o.expressions,
                inputs=checks, scorer={k: sha(GATES / k) for k in other})
    write_identity(o.out, info, o.resume)
    switches = ("transport", "packed", "split", "relations", "select_inputs", "open_calls")
    return (identity, *(str(int(settings[k])) for k in switches), settings['required_answers'])


def artifacts(folder):
    return {p.name: sha(p) for p in folder.iterdir() if p.suffix in (".tsv", ".sexp")}


def verified_report(folder):
    report = json.loads((folder / "complete.json").read_text())
    if (report["arm"] != folder.name or not report["sha256"]
            or artifacts(folder) != report["sha256"]):
        raise RuntimeError(f"Changed results in {folder}")
    return report


def worker(o, runtime, arm, omit="-"):
    identity, transport, packed, split, relations, select, calls, required = runtime
    label = arm if omit == "-" else f"omit-{omit}"
    dst = o.out / label
    if dst.exists():
        if o.resume and (dst / "complete.json").exists():
            return verified_report(dst)
        raise RuntimeError(f"Destination in use {dst}")
    temp = o.out / f".{label}-{time.time_ns()}"
    temp.mkdir()
    cmd = [o.sbcl, "--noinform", "--dynamic-space-size", str(o.heap), "--script", "gates/x5-score.lisp",
           str(o.state), identity, str(temp) + "/", arm, omit, transport, packed, str(o.budget), str(o.limit),
           "1" if o.diagnostic else "0", split, relations, select, calls, required]
    t0 = time.monotonic()
    with (temp / "worker.log").open("w") as log:
        result = subprocess.run(cmd, cwd=ROOT, stdout=log, stderr=subprocess.STDOUT)
    if result.returncode:
        raise RuntimeError(f"{label} failed with status {result.returncode}. Inspect {temp / 'worker.log'}")
    report = dict(arm=label, elapsed=time.monotonic() - t0)
    if arm != "info":
        with (temp / "tasks.tsv").open() as f:
            cases = list(csv.DictReader(f, delimiter="\t"))
        expected = expected_tasks(o)
        count = len(expected)
        if len(cases) != count or {r["task"] for r in cases} != expected:
            raise RuntimeError(f"Unexpected case counts or identifiers for {label}")
        report.update(tasks=count, checked=sum(r["verdict"] == "checked" for r in cases),
                      wrong=sum(r["verdict"] == "wrong" for r in cases),
                      search=sum(int(r["search"]) for r in cases),
                      verification=sum(int(r["verification"]) for r in cases))
    report["sha256"] = artifacts(temp)
    (temp / "complete.json").write_text(json.dumps(report, sort_keys=True, indent=2) + "\n")
    temp.rename(dst)
    print(f"{label:15} {report.get('checked', '-')}/{report.get('wrong', '-')} "
          f"{report.get('search', '-')} cells in {report['elapsed']:.2f}s", flush=True)
    return report


def score(o):
    runtime = configure(o)
    worker(o, runtime, "info")
    with (o.out / "info/entries.tsv").open() as f:
        active = [r["name"] for r in csv.DictReader(f, delimiter="\t") if int(r["active"])]
    work = [(arm, "-") for arm in o.arms]
    if not o.skip_ablations:
        work.extend(("omit", name) for name in active)
    with ThreadPoolExecutor(max_workers=o.jobs) as pool:
        running = [pool.submit(worker, o, runtime, *args) for args in work]
        try:
            reports = [item.result() for item in as_completed(running)]
        except BaseException:
            for item in running:
                item.cancel()
            raise
    reports.sort(key=lambda rec: rec["arm"])
    (o.out / "totals.json").write_text(json.dumps(reports, indent=2, sort_keys=True) + "\n")
    print(f"Finished {len(reports)} arms, {len(active)} active names in {o.out}", flush=True)


def checkpoint_name(name):
    if not re.fullmatch(r'state|pass1|h(?:0[1-9]|[1-9][0-9]+)|c[1-9][0-9]*', name):
        raise argparse.ArgumentTypeError("Use state, pass1, h01 ... or a saved work threshold cN")
    return name


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("run", type=Path)
    parser.add_argument("--checkpoint", type=checkpoint_name, default="h01")
    parser.add_argument("--out", type=Path)
    parser.add_argument("--arms", nargs="+", choices=ARMS + ("no-order", "no-degree", "rebuild", "wake",
                                                            "relations", "no-relations", "select-inputs",
                                                            "no-requirements", "guarded-requirements",
                                                            "open-calls", "same-trace", "no-calls",
                                                            "required-off", "required-reject", "required-first",
                                                            "required-all", "required-dependent", "no-contexts",
                                                            "no-productions"))
    parser.add_argument("--jobs", type=int, default=8)
    parser.add_argument("--sbcl", default="sbcl")
    parser.add_argument("--heap", type=int, default=6000)
    parser.add_argument("--budget", type=int, default=5000000)
    parser.add_argument("--limit", type=int, default=0, help="prefix per stream, zero for all")
    parser.add_argument("--expressions", type=int, default=240,
                        help="Expected size of each paired stream, before any prefix limit")
    parser.add_argument("--diagnostic", action="store_true")
    parser.add_argument("--resume", action="store_true")
    parser.add_argument("--skip-ablations", action="store_true")
    o = parser.parse_args()
    o.run = o.run.resolve()
    if not o.arms:
        settings = json.loads((o.run / "manifest.json").read_text())["settings"]
        o.arms = ARMS + (("no-order", "no-degree") if settings["transport"] else ())
        if settings.get("relations"):
            o.arms += ("no-relations",)
        if settings.get("open_calls"):
            o.arms += ("no-calls", "same-trace")
        if settings.get("required_answers") != "off":
            o.arms += ("required-off",)
        if settings.get("learn_productions"):
            o.arms += ("no-productions",)
        if settings.get("nominate_contexts"):
            o.arms += ("no-contexts",)
        if settings.get("select_inputs"):
            o.arms += ("no-requirements", "guarded-requirements")
        if settings.get("packed"):
            o.arms += ("rebuild",)
    if o.expressions <= 0:
        parser.error("Provide a positive number of paired expressions")
    if o.jobs <= 0 or o.budget <= 0 or o.limit < 0 or len(set(o.arms)) != len(o.arms):
        parser.error("Provide positive jobs and budget, a nonnegative limit and distinct arms")
    o.state = o.run / (o.checkpoint + ".sexp")
    o.out = (o.out or o.run / ("diagnostic" if o.diagnostic else "score") / o.checkpoint).resolve()
    o.out.mkdir(exist_ok=True, parents=True)
    with (o.out / "score.lock").open("a") as lock, (o.run / "run.lock").open("a") as training:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        if o.checkpoint == "state":
            fcntl.flock(training, fcntl.LOCK_SH | fcntl.LOCK_NB)
        score(o)


if __name__ == "__main__":
    main()
