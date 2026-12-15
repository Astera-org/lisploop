"""Price released syntax and dependent call deductions on the same ground tasks.

Use the v2 directory of a syntaxLoop restore as the working directory.
"""
from argparse import ArgumentParser
from pathlib import Path
import runpy
import subprocess
import sys

P = runpy.run_path(str(Path(__file__).with_name("integrated.py")))
CLOCK, ENDPOINTS, MARKS, WORK = (P[k] for k in ("CLOCK","ENDPOINTS","MARKS","WORK"))
SEEDS = (71317,74729)
BASE = ("--transport --packed --split --select-inputs --acquisition roots --admission probe-unseen "
        "--confirm-model --open-calls --infer-callbacks --nominate-contexts --required-answers").split()
VARIANTS = {
    "s": [*BASE,"first"],
    "d": [*BASE,"dependent"],
    "g": [*BASE,"first","--learn-productions"],
    "b": [*BASE,"dependent","--learn-productions"],
}
PAIRS = 144


def arms(variant, checkpoint, scorer, variants=VARIANTS):
    swap = "required-first" if "dependent" in variants[variant] else "required-dependent"
    if checkpoint in ENDPOINTS or checkpoint in WORK:
        controls = [*P["arms"](variant,checkpoint,scorer,variants),"no-contexts","required-off"]
    else:
        controls = ["cold","full","library","no-calls"]
    if "--learn-productions" in variants[variant] or checkpoint in ENDPOINTS:
        controls.append("no-productions")
    return [*controls,swap]


def command(o):
    path = Path("gates/results") / f"{o.variant}{o.seed}"
    if o.score:
        names = arms(o.variant,o.score,runpy.run_path("gates/x5-score.py"))
        assert len(names)==len(set(names))
        args = ["gates/x5-score.py",path,"--checkpoint",o.score,"--jobs",o.jobs,
                "--expressions",PAIRS,"--arms",*names]
        if o.score not in ENDPOINTS:
            args.append("--skip-ablations")
    else:
        limit = ["--steps",o.steps] if o.steps else ["--seconds",36000]
        args = ["gates/x5.py","--out",path,"--seed",o.seed,"--heap",o.heap,
                *limit,*VARIANTS[o.variant],"--at-cells",*MARKS]
    if o.resume:
        args.append("--resume")
    return [sys.executable,"-I",*map(str,args)]


if __name__=="__main__":
    cli = ArgumentParser(description=__doc__)
    cli.add_argument("variant",choices=list(VARIANTS))
    cli.add_argument("seed",type=int,choices=SEEDS)
    action = cli.add_mutually_exclusive_group(required=True)
    action.add_argument("--train",action="store_true")
    action.add_argument("--steps",type=int,help="Replay a cumulative number of jobs")
    action.add_argument("--score",choices=CLOCK+WORK)
    cli.add_argument("--jobs",type=int,default=1)
    cli.add_argument("--heap",type=int,default=36000)
    cli.add_argument("--resume",action="store_true")
    opt = cli.parse_args()
    if min(opt.jobs,opt.heap,opt.steps if opt.steps is not None else 1)<=0:
        cli.error("Expect a positive job count, heap and step count")
    cmd = command(opt)
    print(*cmd,flush=True)
    subprocess.run(cmd,check=True)

