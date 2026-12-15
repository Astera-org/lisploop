"""Replay the pilot with identical service controls at work and job boundaries."""
from argparse import ArgumentParser
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
import runpy
import subprocess
import sys

HERE = Path(__file__).resolve().parent
P = runpy.run_path(str(HERE/"unseen-pilot.py"))
NAMES = P["NAMES"][:-1]
KEYS = ["c"+str(v) for v in P["WORK"]]+["state"]
ARMS = ["cold","full","library","no-calls","no-policy","no-words"]


def score(o):
    v = o.kernel.resolve()/"v2"
    def work(item):
        tag,key = item
        name = Path("gates/results")/tag
        cmd = [sys.executable,"-I","gates/x5-score.py",name,"--expressions","128","--checkpoint",key,
               "--jobs",str(o.slots),"--arms",*ARMS]
        if key!="state":
            cmd.append("--skip-ablations")
        if o.resume:
            cmd.append("--resume")
        with (v/f"{name}-{key}.log").open("a" if o.resume else "x") as f:
            subprocess.run(cmd,check=True,cwd=v,stdout=f,stderr=subprocess.STDOUT)
    with ThreadPoolExecutor(max_workers=o.jobs) as pool:
        list(pool.map(work,[(t,k) for k in (o.keys or KEYS) for t in (o.names or NAMES)]))


if __name__=="__main__":
    p = ArgumentParser(description=__doc__)
    p.add_argument("kernel",type=Path)
    p.add_argument("--jobs",type=int,default=2,help="Concurrent releases")
    p.add_argument("--slots",type=int,default=1,help="Concurrent arms per release")
    p.add_argument("--names",nargs="+",choices=NAMES)
    p.add_argument("--keys",nargs="+",choices=KEYS)
    p.add_argument("--resume",action="store_true")
    score(p.parse_args())
