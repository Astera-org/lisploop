"""Check retained branch search against both controlled experiments."""
import argparse
import runpy
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

D = Path(__file__).resolve().parent
read = runpy.run_path(str(D/"demand-service.py"))["inspect"]
T = D/"results"/"requirements"


def verify(tree, work, jobs):
    work.mkdir(parents=True)
    controls=T/"conditional"
    compare = []
    for suite in ("public/1darc","public/lf250","public/eclist","x7-lifted"):
        for scope in ("lib","cold"):
            old = controls/"public"/(Path(suite).name+"-"+scope+".tsv")
            compare.append((old,"demand-service",[suite,scope,"all",3000000,"guarded"],{"guarded"}))
    for panel, script, count in (("extra","make-guards",3),("recurrences","make-recurrences",2)):
        data = work/(panel+".sexp")
        subprocess.run([sys.executable,"-I",D/(script+".py"),data],check=True)
        for i in range(count):
            old = controls/panel/"trials"/f"{i}.tsv"
            compare.append((old,"recurrences",[data,i,count,5000000,"strict","guarded"],{"strict","guarded"}))
    compare.append((T/"branches.tsv","refute-folds",["--branches"],{"guarded","off"}))
    def run(job):
        old, script, inputs, methods = job
        output = work/old.relative_to(T)
        output.parent.mkdir(parents=True,exist_ok=True)
        print(output.relative_to(work),flush=True)
        with output.open("x") as out:
            subprocess.run(["sbcl","--noinform","--dynamic-space-size","13000","--script",D/(script+".lisp"),
                            *map(str,inputs)],cwd=tree/"v2",stdout=out,check=True)
        previous = [r for r in read(old) if r["method"] in methods]
        values = [r for r in read(output) if r["method"] in methods]
        assert previous == values, old
        return len(values)
    with ThreadPoolExecutor(max_workers=jobs) as pool:
        print(sum(pool.map(run,compare)), "released comparisons reproduced.")


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("tree",type=Path)
    p.add_argument("work",type=Path)
    p.add_argument("--jobs",type=int,default=3)
    o=p.parse_args()
    verify(o.tree.resolve(),o.work.resolve(),o.jobs)
