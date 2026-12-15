"""Summarize only final, independently checked answers for each feedback policy."""
import argparse
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import runpy
import subprocess
import sys

D=Path(__file__).resolve().parent
tools=runpy.run_path(str(D/"demand-service.py"))
read,write=tools["inspect"],tools["write"]
arms = ["guarded","source","source-full"]
modes = ["single","sequential","counterexample"]


direct_arms = ['guarded','direct','rivals']


def run(tree,out,jobs,arms=arms,direct=False):
    data=out.parent/"feedback.sexp"
    (out/"trials").mkdir(parents=True)
    subprocess.run([sys.executable,"-I",D/("make-direct-feedback.py" if direct else "make-feedback.py"),data],check=True)

    def part(i):
        file=out/"truth.txt" if i<0 else out/"trials"/f"{i}.tsv"
        print(file,flush=True)
        with file.open("x") as stream:
            subprocess.run(["sbcl","--noinform","--dynamic-space-size","12000","--script",
                            D/"selection-feedback.lisp",data,str(max(i,0)),"5",
                            "0" if i<0 else ("1250000" if direct else "10000000"),*arms],stdout=stream,cwd=tree/"v2",check=True)
    with ThreadPoolExecutor(max_workers=jobs) as pool:
        list(pool.map(part,range(-1,5)))


def good(r):
    return r["status"]=="consistent" and r["near"]==r["far"]=="96"


def bad(r):
    return r["status"]=="consistent" and not good(r)


def describe(pairs):
    rows=[y for x,y in pairs]
    return dict(n=len(rows),checked=sum(map(good,rows)),wrong=sum(map(bad,rows)),
                gained=sum(not good(x) and good(y) for x,y in pairs),
                lost=sum(good(x) and not good(y) for x,y in pairs),
                contradicted=sum(int(r["violations"])>0 for r in rows),
                recovered=sum(good(r) and int(r["violations"])>0 for r in rows),
                budget=sum(r["status"]=="budget" for r in rows),
                **{k:sum(int(r[k]) for r in rows)
                   for k in ("extra","rounds","cost","queries","selected","hit","judge")})


def verify(out,arms=arms,direct=False):
    examples=defaultdict(dict)
    for i in range(5):
        for row in read(out/"trials"/f"{i}.tsv"):
            k=int(row["id"])
            key=(row["method"],row["mode"])
            assert 1<=k<=(32 if direct else 128) and (k-1)%5==i
            case=(row["block"],k)
            assert key not in examples[case]
            if direct:
                assert row["block"] in {"self","other","vector","indexed","shift"}
            else:
                assert row["block"]==("first","second","ambient","shifted")[(k-1)//32]
                assert row["block"]=="shifted" or row["violations"]==row["possible"]=="0"
            assert 0<=int(row["queries"])<=int(row["cost"])<=(1250000 if direct else 10000000)
            assert 0<=int(row["violations"])<=int(row["extra"])<=7
            assert 1<=int(row["rounds"])<=8
            if row["status"]=="consistent":
                assert row["final"]=="solved" and row["pool"]=="64"
            examples[case][key]=row
    assert len(examples)==(160 if direct else 128)
    pairs=defaultdict(list)
    for k,rows in sorted(examples.items(),key=lambda p:p[0][1]):
        assert set(rows)=={(m,t) for m in arms for t in modes}
        for (method,mode),r in rows.items():
            for ref in dict.fromkeys([(method,"single"),(arms[0],mode),(method,"sequential")]):
                for name in ("all",r["block"]):
                    pairs[name,*ref,method,mode].append((rows[ref],r))
    write(out/"summary.tsv",[dict(block=b,base=a,reference=t,method=m,mode=x,**describe(rows))
                             for (b,a,t,m,x),rows in pairs.items()])


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("out",type=Path)
    p.add_argument("--tree",type=Path)
    p.add_argument("--jobs",type=int,default=4)
    p.add_argument("--direct",action="store_true")
    o=p.parse_args()
    names=direct_arms if o.direct else arms
    if o.tree:
        run(o.tree.resolve(),o.out.resolve(),o.jobs,names,o.direct)
    verify(o.out,names,o.direct)

