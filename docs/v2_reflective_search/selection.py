"""Test the conditional use of a preserved origin in a pair of expressions."""
import argparse
import runpy
import subprocess
import sys
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

D = Path(__file__).resolve().parent
j = runpy.run_path(str(D/"joint-service.py"))
read,write,T,helpers = (j[k] for k in ("read","write","T","helpers"))
panels = {**j["inputs"],"selectors":("make-select",128,4)}
arms = "guarded source source-control source-full source-ambient".split()
more = arms+["joint-local"]
public = more+["joint"]
ref = T/"joint-service"


def rerun(tree,out,jobs,methods=arms,selectors=more,wide=public,check=True,panels=panels):
    out.mkdir(parents=True)
    commands=[]
    for panel,(generator,_,count) in panels.items():
        sample=out.parent/(panel+".sexp")
        subprocess.run([sys.executable,"-I",D/(generator+".py"),sample],check=True)
        if panel=="selectors":
            commands.append((out/"reference.txt","recurrences",sample,0,1,0))
        for i in range(count):
            names=selectors if panel=="selectors" else methods
            commands.append((out/panel/"trials"/f"{i}.tsv","recurrences",sample,i,count,5000000,*names))
    if check:
        commands.append((out/"check.tsv","selection-check"))
    for name,opts in (("counts",[]),("branches",["--branches"])):
        commands.append((out/(name+".tsv"),"refute-folds",*opts,*methods))
    for suite in ("public/eclist","public/lf250","public/1darc","x7-lifted"):
        for role in ("lib","cold"):
            file=out/"public"/(Path(suite).name+"-"+role+".tsv")
            commands.append((file,"demand-service",suite,role,"all",3000000,*wide))

    def run(spec):
        file,script,*args=spec
        file.parent.mkdir(parents=True,exist_ok=True)
        print(file,flush=True)
        with file.open("x") as stream:
            subprocess.run(["sbcl","--noinform","--dynamic-space-size","13000","--script",D/(script+".lisp"),
                            *map(str,args)],stdout=stream,cwd=tree/"v2",check=True)
    with ThreadPoolExecutor(max_workers=jobs) as pool:
        list(pool.map(run,commands))


def contrasts(methods):
    base=[(methods[0],m) for m in methods]
    extra=[("source-control","source"),("source-ambient","source-full"),("source","source-full"),
           ("joint-local","source"),("joint","source-full")]
    if "rivals" in methods:
        extra.extend([("root","review"),("direct","rivals"),("rivals","extended"),("root","direct")])
    return base+[(a,b) for a,b in extra if a in methods and b in methods and a!=methods[0]]


def compare(grouped,decisions,labels,row,pairs):
    for b,m in pairs:
        a,r=row[b],row[m]
        for label in labels:
            grouped[label,b,m].append((a,r))
        if r["program"]!=a["program"] or r["verdict"]!=a["verdict"]:
            decisions.append(dict(sample=labels[0],**r,**{"old-"+k:a[k] for k in ("method","verdict","program","work")}))


def summary(out,grouped,decisions,wide):
    results=[]
    for (tag,b,m),pairs in grouped.items():
        if wide:
            info=dict(**helpers["tools"]["stats"](tag,m,pairs),base=b)
        else:
            info=helpers["describe"](tag,b,m,pairs)
        if "d-reviewed" in pairs[0][1]:
            for key in ("d-reviewed","d-rival-cost","d-retained","d-stopped"):
                info[key]=sum(int(y[key]) for x,y in pairs)
        info["abstain"]=sum(y["verdict"].startswith("underdetermined") for x,y in pairs)
        info["residual"]=sum(y["verdict"]=="solved-with-residual" for x,y in pairs)
        results.append(info)
    write(out/("service.tsv" if wide else "totals.tsv"),results)
    write(out/("service-decisions.tsv" if wide else "decisions.tsv"),decisions)


def study(out,methods=arms,selectors=more,panels=panels):
    grouped,decisions=defaultdict(list),[]
    for panel,(_,n,_) in panels.items():
        names=selectors if panel=="selectors" else methods
        data=j["cases"](out/panel,names,panel,n)
        if panel!="selectors":
            same=[k for k in names if k in j["controls"]]
            j["verify"](j["cases"](ref/panel,j["controls"],panel,n),data,same)
        for (kind,i),row in sorted(data.items()):
            tags=[panel+"/"+kind]
            if panel=="selectors":
                tags.append(tags[0]+"/"+("first","second","ambient","shifted")[(i-1)//32])
            compare(grouped,decisions,tags,row,contrasts(names))
    summary(out,grouped,decisions,False)

def comparisons(out,methods=public):
    grouped,decisions=defaultdict(list),[]
    files=sorted((out/"public").glob("*.tsv"))
    assert len(files)==8
    for f in files:
        old=read(T/"conditional"/"public"/f.name)
        now=read(f)
        same=set(methods)&{"off","guarded","feedback"}
        for a,b in zip((r for r in old if r["method"] in same),
                       (r for r in now if r["method"] in same),strict=True):
            assert a=={key:b[key] for key in a}
            assert all(b[key]=="0" for key in b.keys()-a.keys())
        data=defaultdict(dict)
        for r in now:
            k=r["i"],r["name"]
            assert r["method"] not in data[k]
            data[k][r["method"]]=r
            assert r["d-unverified"]=="0" and r["verdict"]!="defect"
            assert 0<=int(r["d-paid"])<=int(r["work"])<=min(3000000,int(r["paid"]))
        for k,row in data.items():
            assert list(row)==methods
            compare(grouped,decisions,[f.stem,"all"],row,contrasts(methods))
    assert len(grouped["all",methods[0],methods[0]])==2974
    summary(out,grouped,decisions,True)


def challenges(out,methods=arms):
    for name in ("counts","branches"):
        rows=read(out/(name+".tsv"))
        old=read(ref/(name+".tsv"))
        same=set(j["controls"])&set(methods)
        assert [r for r in rows if r["method"] in same]==[r for r in old if r["method"] in same]
        for m in methods:
            assert len([r for r in rows if r["method"]==m])==len(old)//len(j["controls"])
        for r in rows:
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
    if o.tree:
        rerun(o.tree.resolve(),out,o.jobs)
    study(out)
    comparisons(out)
    challenges(out)
