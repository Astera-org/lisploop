"""Generate, check and solve five applications of each of 32 conditions."""
import argparse
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import runpy
import subprocess
import sys

D=Path(__file__).resolve().parent
study=runpy.run_path(str(D/"origin.py"))
arms=study["arms"]
data=study["g"]
read,write=data["read"],data["write"]


def replay(tree,out,jobs,arms=arms):
    sample=out.parent/"direct.sexp"
    (out/"trials").mkdir(parents=True)
    subprocess.run([sys.executable,"-I",D/"make-direct.py",sample],check=True)

    def trial(i):
        dest=out/"truth.txt" if i<0 else out/"trials"/f"{i}.tsv"
        print(dest,flush=True)
        with dest.open("x") as stream:
            subprocess.run(["sbcl","--dynamic-space-size","12000","--script",D/"recurrences.lisp",
                            sample,str(max(i,0)),"3","0" if i<0 else "1250000",*arms],
                           stdout=stream,cwd=tree/"v2",check=True)
    with ThreadPoolExecutor(max_workers=jobs) as pool:
        list(pool.map(trial,range(-1,3)))


def report(out,arms=arms):
    groups=defaultdict(dict)
    for k in range(3):
        for r in read(out/"trials"/f"{k}.tsv"):
            m=r["method"]
            kind,i=r["suite"],int(r["i"])
            assert kind in {"self","vector","other","indexed","shift"}
            assert m in arms and 1<=i<=32 and (i-1)%3==k
            assert r["verdict"]!="defect" and r["d-unverified"]=="0"
            assert 0<=int(r["d-paid"])<=int(r["work"])<=min(1250000,int(r["paid"]))
            assert m not in groups[kind,i]
            groups[kind,i][m]=r
    assert len(groups)==160
    pairs=defaultdict(list)
    changes=[]
    extra=[("root","direct"),("source-full","direct"),("root","review"),("direct","rivals"),("rivals","extended")]
    methods=[(arms[0],m) for m in arms]+[(b,m) for b,m in extra if b in arms and m in arms]
    for (name,i),row in sorted(groups.items()):
        assert list(row)==arms
        labels=[name,"all",name+"/"+("short" if i<=16 else "long")]
        data["compare"](pairs,changes,labels,row,methods)
    data["summary"](out,pairs,changes,False)


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("folder",type=Path)
    p.add_argument("--tree",type=Path)
    p.add_argument("--jobs",type=int,default=3)
    o=p.parse_args()
    if o.tree:
        replay(o.tree.resolve(),o.folder.resolve(),o.jobs)
    report(o.folder.resolve())
