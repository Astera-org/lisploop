"""Train the two pilot orders. M checks a restart while placements are pending."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import argparse
import runpy
import shutil
import subprocess
import sys

D = Path(__file__).resolve().parent
F = runpy.run_path(str(D / "integrated.py"))["VARIANTS"]["f"]
G = [s if s!="general-first" else "probe-unseen" for s in F]
WORK = (4_000_000_000,10_000_000_000)
NAMES = ["g45247","p45247","g50417","p50417","m45247"]


def options(name):
    return F if name.startswith("g") else G


def train(v,name,limit,resume=False):
    folder = Path("gates/results")/name
    command = [sys.executable,"-I","gates/x5.py","--out",folder,"--seed",name[1:],"--heap","14000",
               "--steps",str(limit),*options(name),"--at-cells",*map(str,WORK)]
    if resume:
        command.append("--resume")
    with (v/f"{folder}-{limit}.log").open("x") as log:
        subprocess.run(command,cwd=v,stdout=log,stderr=subprocess.STDOUT,check=True)


def pilot(o):
    v = o.kernel.resolve()/"v2"
    def run(name):
        if name.startswith("m"):
            folder=v/"gates/results"/name
            train(v,name,80)
            shutil.copyfile(folder/"state.sexp",folder/"prefix.sexp")
            train(v,name,120,True)
        else:
            train(v,name,1600)
    with ThreadPoolExecutor(max_workers=o.jobs) as pool:
        list(pool.map(run,o.names or NAMES))


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("kernel",type=Path)
    p.add_argument("--jobs",type=int,default=2)
    p.add_argument("--names",nargs="+",choices=NAMES)
    pilot(p.parse_args())
