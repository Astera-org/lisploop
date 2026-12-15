"""Compare the service schedule on the independent function-development panel."""
import argparse
from pathlib import Path
from hashlib import sha256
import runpy
import subprocess
from concurrent.futures import ThreadPoolExecutor

D = Path(__file__).resolve().parent
P = runpy.run_path(str(D / "integrated.py"))
SOURCE = P["WORK"][0]+".sexp"
VERSIONS = ("quotientCalls","groundMaps","localMaps","placed")
NAMES = [k+str(s) for s in P["SEEDS"] for k in P["VARIANTS"]]


def run(o):
    o.out.mkdir(parents=True,exist_ok=True)
    verify = runpy.run_path(str(o.source.resolve() / "v2/gates/x5.py"))["verify_checkpoint"]
    args = []
    for run in NAMES:
        folder = o.source.resolve() / "v2/gates/results" / run
        path = folder / SOURCE
        verify(path)
        args.extend([run, path, sha256((folder/"manifest.json").read_bytes()).hexdigest()])
    def work(pair):
        name,tree = pair
        dest = o.out.resolve() / (name+".tsv")
        cmd = ["sbcl","--dynamic-space-size","9000","--script",D/"schedule-service.lisp",
               o.data.resolve()/"validation.sexp",dest,*args]
        subprocess.run(cmd, cwd=tree.resolve()/"v2", check=True)
    jobs = [] if o.only else list(zip(VERSIONS,[o.source,o.productions,o.local,o.placed],strict=True))
    jobs.extend((tag,Path(tree)) for tag,tree in o.extra)
    assert jobs and len({tag for tag,_ in jobs})==len(jobs)
    with ThreadPoolExecutor(max_workers=o.jobs) as pool:
        list(pool.map(work,jobs))


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("out",type=Path)
    p.add_argument("data",type=Path)
    for k in ("source","productions","local","placed"):
        p.add_argument(k,type=Path)
    p.add_argument("--jobs",type=int,default=2)
    p.add_argument("--extra",action="append",default=[],nargs=2,metavar=("NAME","TREE"))
    p.add_argument("--only",action="store_true",help="Run just --extra, keeping the original states")
    run(p.parse_args())
