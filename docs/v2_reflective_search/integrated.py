"""The integrated X5 factorial. Run from the restored tree's v2 directory."""
from argparse import ArgumentParser
from pathlib import Path
import runpy
import subprocess
import sys

BASE = "--transport --packed --split --admission general-first --acquisition roots --select-inputs".split()
SEEDS = (31981, 36913)
VARIANTS = {
    "n": BASE,
    "o": [*BASE, "--open-calls"],
    "l": [*BASE, "--infer-callbacks"],
    "f": [*BASE, "--infer-callbacks", "--open-calls"],
}
CLOCK = [f"h{i:02d}" for i in range(1, 11)]
ENDPOINTS = ("h01","h10")
MARKS = (30_000_000_000, 240_000_000_000)
WORK = [f"c{k}" for k in MARKS]


def arms(variant, checkpoint, scorer, variants=VARIANTS):
    swap = "no-calls" if "--open-calls" in variants[variant] else "open-calls"
    if checkpoint in ENDPOINTS:
        return [*scorer["ARMS"],"no-order","no-degree","rebuild","no-requirements",
                "guarded-requirements","same-trace",swap]
    if checkpoint in WORK:
        return ["cold","full","library","no-policy","no-words","no-theory","no-guards","same-trace",swap]
    return ["full","library","no-policy","no-words","no-theory","no-guards",swap]


def command(o, variants=VARIANTS, selector=arms):
    path = Path("gates/results") / f"{o.variant}{o.seed}"
    if o.score:
        names=selector(o.variant,o.score,runpy.run_path("gates/x5-score.py"),variants)
        args=["gates/x5-score.py",path,"--checkpoint",o.score,"--jobs",o.jobs,"--expressions",128,"--arms",*names]
        if o.score not in ENDPOINTS:
            args.append("--skip-ablations")
    else:
        length=["--steps",o.steps] if o.steps else ["--seconds",36000]
        args=["gates/x5.py","--out",path,"--seed",o.seed,"--heap",o.heap,
              *length,*variants[o.variant],"--at-cells",*MARKS]
    if o.resume:
        args.append("--resume")
    return [sys.executable,"-I",*map(str,args)]


def execute(description=__doc__, variants=VARIANTS, seeds=SEEDS, selector=arms):
    cli=ArgumentParser(description=description)
    cli.add_argument("variant",choices=list(variants))
    cli.add_argument("seed",type=int,choices=seeds)
    mode=cli.add_mutually_exclusive_group(required=True)
    mode.add_argument("--train",action="store_true")
    mode.add_argument("--steps",type=int,help="Replay a cumulative number of jobs")
    mode.add_argument("--score",choices=CLOCK+WORK)
    cli.add_argument("--jobs",type=int,default=1)
    cli.add_argument("--heap",type=int,default=36000)
    cli.add_argument("--resume",action="store_true")
    options=cli.parse_args()
    if min(options.jobs,options.heap,options.steps if options.steps is not None else 1)<=0:
        cli.error("Expect positive jobs, heap and step count")
    cmd=command(options,variants,selector)
    print(*cmd,flush=True)
    subprocess.run(cmd,check=True)


if __name__=="__main__":
    execute()
