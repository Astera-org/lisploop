"""Run fixed-state tests of necessary step observations on 192 validation tasks."""
import argparse
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha256
from pathlib import Path
import runpy
import subprocess

D = Path(__file__).resolve().parent
P = runpy.run_path(str(D / "unseen-pilot.py"))
NAMES = P["NAMES"][:-1]
KEYS = ["c"+str(v) for v in P["WORK"]]
MODES = ["ordinary","prefix","slice"]


def run(o):
    verify = runpy.run_path(str(o.states.resolve() / "v2/gates/x5.py"))["verify_checkpoint"]
    o.out.mkdir(parents=True,exist_ok=True)
    def start(pair):
        name,key = pair
        state = o.states.resolve() / "v2/gates/results" / name
        path = state / (key+".sexp")
        verify(path)
        dest = o.out.resolve() / (name+"-"+key+".tsv")
        args = [o.data.resolve()/"validation.sexp",dest,name,key,path,
                sha256((state/"manifest.json").read_bytes()).hexdigest(),*o.modes]
        subprocess.run(["sbcl","--dynamic-space-size","7500","--script",
                        D/"step-service.lisp",*args],cwd=o.kernel.resolve()/"v2",check=True)
    with ThreadPoolExecutor(max_workers=o.jobs) as pool:
        list(pool.map(start,[(n,k) for k in o.keys for n in o.names]))


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("out",type=Path)
    p.add_argument("data",type=Path)
    p.add_argument("kernel",type=Path)
    p.add_argument("states",type=Path,help="The completed admission pilot from probes")
    p.add_argument("--names",nargs="+",choices=NAMES,default=NAMES)
    p.add_argument("--keys",nargs="+",choices=KEYS,default=KEYS)
    p.add_argument("--modes",nargs="+",choices=MODES+['predicate'],default=MODES)
    p.add_argument("--jobs",type=int,default=2)
    run(p.parse_args())
