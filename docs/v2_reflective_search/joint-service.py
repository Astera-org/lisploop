"""Run or validate the full solver on hidden joint contexts and the earlier controls."""
import argparse
import runpy
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from collections import defaultdict

D=Path(__file__).resolve().parent
T=D/"results"/"requirements"
helpers=runpy.run_path(str(D/"recurrences.py"))
stats=helpers["tools"]
read,write,ok,wrong=(stats[k] for k in ("inspect","write","ok","wrong"))
inputs = {"recurrences":("make-recurrences",128,2), "extra":("make-guards",192,3), "pairs":("make-joint",96,3)}
controls = "off guarded local joint joint-local".split()


def rerun(out,tree,work,arms,jobs):
    calls=[]
    for panel,(generator,n,j) in inputs.items():
        data=work/(panel+".sexp")
        script=D/(generator+".py")
        subprocess.run([sys.executable,"-I",script,data],check=True)
        (out/panel/"trials").mkdir(parents=True)
        for i in range(j):
            calls.append((out/panel/"trials"/f"{i}.tsv", "recurrences",data,i,j,5000000,*arms))
    for name,option in (("counts",[]),("branches",["--branches"])):
        calls.append((out/(name+".tsv"),"refute-folds",*option,*arms))
    def run(item):
        file, program, *opts = item
        print(file,flush=True)
        with file.open("x") as stream:
            subprocess.run(["sbcl","--noinform","--dynamic-space-size","13000","--script",D/(program+".lisp"),
                            *map(str,opts)],cwd=tree/"v2",stdout=stream,check=True)
    with ThreadPoolExecutor(max_workers=jobs) as pool:
        list(pool.map(run,calls))


def cases(folder, methods, panel, n):
    data=defaultdict(dict)
    tags=("call","fold","each") if panel=="pairs" else ("last","trace")
    for f in sorted((folder/"trials").glob("*.tsv")):
        for r in read(f):
            name,i,m=r["suite"],int(r["i"]),r["method"]
            assert name in tags and 1<=i<=n and m in methods
            assert 0<=int(r["d-paid"])<=int(r["work"])<=min(5000000,int(r["paid"]))
            assert r["d-unverified"]=="0" and r["verdict"]!="defect"
            if ok(r) or wrong(r):
                assert r["program"]!="none" and (r["near"]==r["far"]=="96")==ok(r)
            assert m not in data[name,i]
            data[name,i][m]=r
    assert len(data)==n*len(tags)
    for g in data.values():
        assert set(methods)==g.keys()
    return data


def verify(before,after,methods):
    assert before.keys()==after.keys()
    for k in before:
        for m in methods:
            a,b=before[k][m],after[k][m]
            assert a=={key:b[key] for key in a},(k,m,a,b)
            assert all(b[key]=="0" for key in b.keys()-a.keys())


def contrasts(out, methods, base, panels, earlier=None):
    sections=defaultdict(list)
    changes=[]
    for panel in panels:
        n=inputs[panel][1]
        tasks=cases(out/panel,methods,panel,n)
        if earlier:
            verify(cases(earlier/panel,controls,panel,n),tasks,controls)
        elif panel!="pairs":
            first = helpers["trials"](T/"conditional"/panel/"trials",5000000,
                                     "off feedback strict eager guarded".split(),n)
            verify(first,tasks,["off","guarded"])
        for (tag,i),rows in sorted(tasks.items()):
            for b,m in base:
                a,r=rows[b],rows[m]
                tags=[tag]
                if panel=="extra":
                    tags.append(tag+"/"+("item","state","fault")[(i-1)//64])
                if panel=="pairs":
                    tags.append(tag+"/"+("small","nested","branch")[(i-1)//32])
                for label in tags:
                    sections[panel+"/"+label,b,m].append((a,r))
                if r["program"]!=a["program"] or r["verdict"]!=a["verdict"]:
                    changes.append({"sample":panel,**r,**{"old-"+k:a[k] for k in ("method","work","program","verdict")}})
    write(out/"decisions.tsv",changes)
    write(out/"totals.tsv",[helpers["describe"](*k,pairs) for k,pairs in sections.items()])

def challenge(out,earlier=None):
    for name in ("counts","branches"):
        now=read(out/(name+".tsv"))
        if earlier:
            before=read(earlier/(name+".tsv"))
            methods=controls
        else:
            before=read(T/("conditional/challenge.tsv" if name=="counts" else "branches.tsv"))
            methods=["off","guarded"]
        assert [r for r in now if r["method"] in methods]==[r for r in before if r["method"] in methods]
        for r in now:
            if r["mode"]=="counterexample":
                assert int(r["work"])<=int(r["cap"])
                if r["status"]=="consistent":
                    assert r["pool"]==r["pool-ok"]


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("folder",type=Path)
    p.add_argument("--tree",type=Path)
    p.add_argument("--jobs",type=int,default=4)
    o=p.parse_args()
    out=o.folder.resolve()
    methods=controls
    if o.tree:
        out.parent.mkdir(exist_ok=True,parents=True)
        rerun(out,o.tree.resolve(),out.parent,methods,o.jobs)
    contrasts(out,methods,[("off",m) for m in methods]+[("guarded",m) for m in methods[2:]]
              +[("local","joint-local"),("joint","joint-local")],inputs)
    challenge(out)
