"""Price a fixed set of solver policies against a separate finite oracle."""
import argparse
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha256
from pathlib import Path
import runpy
import subprocess

D = Path(__file__).resolve().parent
P = runpy.run_path(str(D/"step-run.py"))
NAMES = P["NAMES"]
KEY = "c10000000000"
METHODS = ["veto","sequential","target","graph","agreed","variants"]


def run(o):
    verify = runpy.run_path(str(o.states.resolve()/"v2/gates/x5.py"))["verify_checkpoint"]
    assert 0<=o.start<o.stop<=192
    o.out.mkdir(parents=True,exist_ok=True)
    def start(name):
        base = o.states.resolve()/"v2/gates/results"/name
        path = base/(KEY+".sexp")
        verify(path)
        identity = sha256((base/"manifest.json").read_bytes()).hexdigest()
        args = [o.data.resolve()/"teacher.sexp", name, path, identity, o.out.resolve()/(name+".tsv"),
                str(o.cap),str(o.start),str(o.stop),*o.methods]
        runner = [D/"function-query.lisp"] if not o.rows else [D/"row-teacher.lisp",o.rows]
        subprocess.run(["sbcl","--dynamic-space-size","7500","--script",*runner,*args],
                       cwd=o.tree.resolve()/"v2",check=True)
    with ThreadPoolExecutor(max_workers=o.jobs) as pool:
        list(pool.map(start,o.names))


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    for name in ("out","data","tree","states"):
        p.add_argument(name,type=Path)
    p.add_argument("--jobs",type=int,default=2)
    p.add_argument("--cap",type=int,default=5000000)
    p.add_argument("--start",type=int,default=0)
    p.add_argument("--rows",choices=("plain","test","ask"))
    p.add_argument("--stop",type=int,default=192)
    p.add_argument("--names",nargs="+",choices=NAMES,default=NAMES)
    p.add_argument("--methods",nargs="+",choices=METHODS,default=METHODS)
    run(p.parse_args())
