"""Adversarial restarts, using only synthesized cases and private copies."""

import argparse
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import runpy
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
CHECK = runpy.run_path(str(Path(__file__).with_name("check_resume.py")))["check"]
OPTIONS = []


def launch(path, steps, args, expected=None, options=None):
    result = subprocess.run([sys.executable, "-I", "gates/x5.py", "--out", str(path),
                             "--seed", "6265", "--steps", str(steps), "--trial", "160000",
                             "--panel", "6", "--transport", *(OPTIONS if options is None else options), *args],
                            cwd=ROOT / "v2", capture_output=True, text=True)
    if expected is None and result.returncode != 0:
        raise SystemExit(result.stdout + result.stderr)
    if expected and (result.returncode == 0 or expected not in result.stdout + result.stderr):
        raise SystemExit(f"Failed to reject {expected} {result.stdout} {result.stderr}")
    if expected:
        print(f"Rejected {expected}", flush=True)
    else:
        with (path / "events.sexp").open("rb") as log:
            actual = sum(1 for _ in log)
        if actual < steps and "All queued work completed" not in result.stdout:
            raise SystemExit(f"Unexpected stop at {actual}/{steps}")
        if actual > steps:
            raise SystemExit(f"Exceeded requested {steps} jobs")
        print(f"Ran {path.name} to job {actual} (limit {steps})", flush=True)


def resume(path, stop, steps):
    launch(path, stop, [])
    launch(path, steps, [], "already present")
    launch(path, steps, ["--resume", "--trial", "160001"], "training parameters")
    if "--relations" in OPTIONS:
        launch(path, steps, ["--resume"], "training parameters", [x for x in OPTIONS if x != "--relations"])
    if "--confirm-model" in OPTIONS:
        launch(path, steps, ["--resume"], "training parameters", [x for x in OPTIONS if x != "--confirm-model"])
    if "--split" in OPTIONS:
        launch(path, steps, ["--resume"], "training parameters", [x for x in OPTIONS if x != "--split"])
    if "--sections" in OPTIONS:
        other = "net" if "net" not in OPTIONS else "gross"
        launch(path, steps, ["--resume", "--sections", other], "training parameters")
    if "--admission" in OPTIONS:
        other = "sweep" if "sweep" not in OPTIONS else "witness-first"
        launch(path, steps, ["--resume", "--admission", other], "training parameters")
    if "--acquisition" in OPTIONS:
        other = "roots" if "roots" not in OPTIONS else "adaptive"
        launch(path, steps, ["--resume", "--acquisition", other], "training parameters")
    for filename, error in (("state.sexp", "State checksum"), ("events.sexp", "Journal checksum")):
        target = path / filename
        original = target.read_bytes()
        try:
            target.write_bytes(b"X" + original[1:])
            launch(path, steps, ["--resume"], error)
            if filename == "events.sexp":
                target.write_bytes(original[:-1])
                launch(path, steps, ["--resume"], "Short journal")
        finally:
            target.write_bytes(original)
    with (path / "events.sexp").open("ab") as out:
        out.write(b"(:step unfinished\n(:job :partial")
    launch(path, steps, ["--resume"])


def check_scores(run):
    cmd = [sys.executable, "-I", "gates/x5-score.py", str(run),
           "--checkpoint", "state", "--diagnostic", "--skip-ablations",
           "--arms", "cold", "full", *(["rebuild"] if "--packed" in OPTIONS else []),
           "--jobs", "2", "--budget", "200000", "--limit", "8"]
    def call(*args, reject=None):
        result = subprocess.run(cmd + list(args), cwd=ROOT / "v2", capture_output=True, text=True)
        if reject:
            if result.returncode == 0 or reject not in result.stdout + result.stderr:
                raise SystemExit("Expected " + reject + result.stdout + result.stderr)
            print(f"Rejected {reject}")
        elif result.returncode:
            raise SystemExit(result.stdout + result.stderr)

    call()
    output = run / "diagnostic" / "state" / "full" / "tasks.tsv"
    first = output.read_bytes()
    call("--resume")
    assert output.read_bytes() == first
    print("Scorer resume preserved the completed tasks.")
    call("--resume", "--limit", "9", reject="configuration differs")
    try:
        output.write_bytes(first + b"unexpected\\n")
        call("--resume", reject="Changed results")
    finally:
        output.write_bytes(first)
    call("--resume")


def main():
    global ROOT
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("out", type=Path)
    parser.add_argument("--stop", type=int, default=389)
    parser.add_argument("--steps", type=int, default=620)
    parser.add_argument("--tree", type=Path, default=ROOT)
    parser.add_argument("--packed", action="store_true")
    parser.add_argument("--split", action="store_true")
    parser.add_argument("--confirm-model", action="store_true")
    parser.add_argument("--joint", action="store_true")
    parser.add_argument("--nominate-uses", action="store_true")
    parser.add_argument("--admission", choices=["sweep", "compositions", "witness-first", "general-first"])
    parser.add_argument("--acquisition", choices=["adaptive", "roots", "standard"])
    parser.add_argument("--staged", action="store_true")
    parser.add_argument("--relations", action="store_true")
    parser.add_argument("--repair-cohorts", action="store_true")
    parser.add_argument("--sections", choices=["off", "net", "gross"])
    o = parser.parse_args()
    ROOT = o.tree.resolve()
    OPTIONS[:] = ["--" + opt.replace("_", "-") for opt in
                  ("packed", "joint", "nominate_uses", "staged", "repair_cohorts", "split", "confirm_model",
                   "relations")
                  if getattr(o, opt)]
    if o.admission:
        OPTIONS.extend(["--admission", o.admission])
    if o.acquisition:
        OPTIONS.extend(["--acquisition", o.acquisition])
    if o.sections:
        OPTIONS.extend(["--sections", o.sections])
    if not 0 < o.stop < o.steps:
        parser.error("Stop must be strictly earlier than the last job.")
    folder = o.out.resolve()
    folder.mkdir(parents=True)
    whole, part = folder / "continuous", folder / "interrupted"
    with ThreadPoolExecutor(max_workers=2) as pool:
        continuous = pool.submit(launch, whole, o.steps, [])
        interrupted = pool.submit(resume, part, o.stop, o.steps)
        continuous.result()
        interrupted.result()
    if len((part / "events.sexp").read_bytes().splitlines()) <= o.stop:
        raise SystemExit("No new work after restart")
    CHECK(whole, part)
    check_scores(part)


if __name__ == "__main__":
    main()
