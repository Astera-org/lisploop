"""Run the prespecified X5 comparison with a pair of frozen solver controls."""
from argparse import ArgumentParser
from pathlib import Path
import runpy
import subprocess
import sys

HERE = Path(__file__).resolve().parent
exp = runpy.run_path(str(HERE / "replica.py"))
MARKS = exp["MARKS"]
BASE = exp["CONDITIONS"]["t"]
SEEDS = (23873, 29641)
VARIANTS = {"t": BASE, "i": [*BASE, "--select-inputs"]}
CLOCK = [f"h{i:02d}" for i in range(1, 11)]
ENDPOINTS = ("h01", "h10")
WORK = [f"c{n}" for n in MARKS]


def arms(variant, checkpoint, scorer):
    # Controls inherit the solver setting of the learner unless switched.
    swap = "select-inputs" if variant == "t" else "no-requirements"
    service = [swap, "guarded-requirements"]
    if checkpoint in ENDPOINTS:
        return [*scorer["ARMS"], "no-order", "no-degree", "rebuild", *service]
    lighter = ["full", *service, *exp["GUIDANCE"]]
    return ["cold", *lighter] if checkpoint in WORK else lighter


def command(opts):
    path = Path("gates/results") / f"{opts.variant}{opts.seed}"
    if opts.score:
        names = arms(opts.variant, opts.score, runpy.run_path("gates/x5-score.py"))
        args = ["gates/x5-score.py", path, "--checkpoint", opts.score,
                "--jobs", opts.jobs, "--arms", *names]
        if opts.score not in ENDPOINTS:
            args.append("--skip-ablations")
    else:
        until = ["--steps", opts.steps] if opts.steps else ["--seconds", 36000]
        args = ["gates/x5.py", "--out", path, "--seed", opts.seed, "--heap", opts.heap,
                *until, *VARIANTS[opts.variant], "--at-cells", *MARKS]
    if opts.resume:
        args.append("--resume")
    return [sys.executable, "-I", *map(str, args)]


if __name__ == "__main__":
    cli = ArgumentParser(description=__doc__)
    cli.add_argument("variant", choices=list(VARIANTS))
    cli.add_argument("seed", type=int, choices=SEEDS)
    mode = cli.add_mutually_exclusive_group(required=True)
    mode.add_argument("--train", action="store_true")
    mode.add_argument("--steps", type=int, help="Replay by number of whole jobs")
    mode.add_argument("--score", choices=CLOCK + WORK)
    cli.add_argument("--resume", action="store_true")
    cli.add_argument("--jobs", type=int, default=1)
    cli.add_argument("--heap", type=int, default=36000)
    o = cli.parse_args()
    if min(o.heap, o.jobs, o.steps if o.steps is not None else 1) <= 0:
        cli.error("Expected positive heap, parallelism and job limit")
    cmd = command(o)
    print(*cmd, flush=True)
    subprocess.run(cmd, check=True)
