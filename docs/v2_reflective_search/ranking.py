"""Run an X5 retry-order condition from a restored rank source tree."""
from argparse import ArgumentParser
from pathlib import Path
import subprocess
import sys

SEEDS = (20477, 26317)
ARMS = {"plain": [], "ranked": ["--rank-retries"],
        "both": ["--relations", "--transport"],
        "both-ranked": ["--relations", "--transport", "--rank-retries"]}
MARKS = tuple(n * 10**9 for n in (15, 30, 60, 90))
COMMON = ["--packed", "--split", "--admission", "witness-first", "--acquisition", "roots"]
SCORING = ("cold", "library", "full")


def execute(*args):
    command = [sys.executable, "-I", *map(str, args)]
    print(*command, flush=True)
    subprocess.run(command, check=True)


def main(opt):
    run = Path("gates/results") / (opt.arm + "-" + str(opt.seed))
    resume = ["--resume"] if opt.resume else []
    if opt.train:
        execute("gates/x5.py", "--out", run, "--heap", 18000, "--seed", opt.seed,
                *COMMON, *ARMS[opt.arm], "--cells", MARKS[-1], "--at-cells", *MARKS, *resume)
    else:
        for n in opt.score:
            execute("gates/x5-score.py", run, "--checkpoint", f"c{n}", "--jobs", opt.jobs,
                    "--arms", *SCORING, "--skip-ablations", *resume)


if __name__ == "__main__":
    p = ArgumentParser(description=__doc__)
    p.add_argument("arm", choices=ARMS)
    p.add_argument("seed", type=int, choices=SEEDS)
    mode = p.add_mutually_exclusive_group(required=True)
    mode.add_argument("--train", action="store_true")
    mode.add_argument("--score", type=int, nargs="+", choices=MARKS)
    p.add_argument("--jobs", type=int, default=1)
    p.add_argument("--resume", action="store_true")
    main(p.parse_args())
