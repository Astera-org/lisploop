"""After all sessions, generate disjoint checks and replay the logged service."""
from collections import defaultdict
from hashlib import sha256
from itertools import combinations
from pathlib import Path
from random import Random
from subprocess import run
import argparse
import json
import runpy

D = Path(__file__).resolve().parent
R = runpy.run_path(str(D/"row-report.py"))
S = runpy.run_path(str(D/"member-run.py"))
DRAWS = {"dev":20270911, "20270814":20270918, "20270828":20270925}
METHODS = S["MODES"]
COUNTS = {"pairs":288, "recurrences":256}
NUM = ("paid rounds labels asks answered overlap teacher membership oracle reconsider "
       "graphs different old_errors errors rival_errors judge").split()


def pool(path,seed,panel):
    multi=panel=="pairs"
    mod="joint" if multi else "recurrences"
    gen=runpy.run_path(str(D/f"make-{mod}.py"))
    rng=Random(seed)
    short,long=[],[]
    for _ in range(10):
        _,_,a,b=gen["frame"](rng)
        for inputs,set_ in [(a,short),(b,long)]:
            set_.extend(inputs if multi else ((x,) for x in inputs))
    path.write_text(gen["render"]((":short",tuple(short),":long",tuple(long)))+"\n")


def evaluate(o):
    work=o.out.resolve()
    base=o.raw.resolve()
    work.mkdir(parents=True)
    cases=[(d,p) for d in DRAWS for p in S["PANELS"]]
    # Do this check before allocating any fresh test inputs.
    for d,p in cases:
        assert sum(1 for _ in (base/d/p/"sessions.sexp").open())==len(METHODS)*COUNTS[p]
    jobs=[]
    hashes=[]
    for d,p in cases:
        f=base/d/p
        prefix=f"{d}-{p}"
        name=p+".sexp"
        reference=f/"reference.sexp"
        clean=(o.dev if d=="dev" else o.more/d/"teachers").resolve()/name
        if o.sparse:
            hashes.append(f"{d}\t{p}\texpanded\t{sha256((f/'expanded.sexp').read_bytes()).hexdigest()}")
        probes=work/(prefix+".sexp")
        pool(probes, DRAWS[d]+(p=="pairs"), p)
        for role,path in (("reference",reference),("inputs",f/"input.sexp"),
                          ("data",clean),("proposed",probes)):
            hashes.append(f"{d}\t{p}\t{role}\t{sha256(path.read_bytes()).hexdigest()}")
        job=[f/"sessions.sexp",d,clean,reference,probes,f/"channel.sexp"]
        jobs.append("("+" ".join(json.dumps(str(x),ensure_ascii=False) for x in job)+(" t)" if o.sparse else " nil)"))
    manifest=work/"panels.sexp"
    manifest.write_text("\n".join(jobs)+"\n")
    (work/"hashes.tsv").write_text("\n".join(hashes)+"\n")
    with (work/"cases.tsv").open("x") as file:
        run(["sbcl","--dynamic-space-size","8000","--script",D/"member-judge.lisp",
             manifest,work/"judge.txt"],stdout=file,cwd=o.kernel/"v2",check=True)
    report(work/"cases.tsv",work/"tables")


def controls(draw):
    path=D/"results"/"trace-review"/draw/"current-oracle"
    if draw=="dev":
        path=D/"results"/"growth"/"oracle-fixed"
    return {(r["suite"],r["id"]):r for panel in S["PANELS"]
            for r in R["read"](path/(panel+".tsv")) if r["method"]=="review"}


def report(path,out):
    data=defaultdict(dict)
    for r in R["read"](path):
        for k in NUM:
            r[k]=int(r[k])
        d,s,i,m=(r[k] for k in ("draw","suite","id","method"))
        assert d in DRAWS and m in METHODS and 1<=int(i)<=R["COUNTS"][s]
        assert m not in data[d,s,i] and 0<=r["answered"]<=r["asks"]<=7
        assert 0<=r["teacher"]<=r["membership"]<=r["paid"]<=5000000
        assert r["status"]!="unverified" and (r["status"]=="consistent")== (r["verdict"]!="miss")
        if m in ("finite","larger"):
            assert not r["asks"] and not r["membership"]
        elif m=="decline":
            assert not r["answered"] and r["asks"]<=1
        data[d,s,i][m]=r
    before={d:controls(d) for d in DRAWS} if "dev" in DRAWS else {}
    assert len(data)==len(DRAWS)*544
    groups,tables=defaultdict(list),defaultdict(list)
    for (d,s,i),arms in sorted(data.items()):
        assert set(arms)==set(METHODS)
        base=arms["finite"]
        fields="status winner paid labels rounds oracle reconsider graphs different program rival".split()
        if d in before:
            control=before[d][s,i]
            diff=[k for k in fields if str(base[k])!=control[k]]
            if diff or base["old"]!=control["verdict"]:
                tables["baseline"].append(dict(draw=d,suite=s,id=i,changed=" ".join(diff),
                                              prior=control["verdict"],now=base["old"]))
            if d!="dev":
                assert not diff and base["old"]==control["verdict"],(d,s,i,diff)
        for key in ((d,s),(d,"all"),("all",s),("all","all")):
            groups[key].append(arms)
        for m,r in arms.items():
            if m!="larger" and not r["asks"]:
                assert all(r[k]==base[k] for k in fields+["old","verdict"] if k!="paid")
            if m=="decline":
                assert all(r[k]==base[k] for k in fields+["old","verdict"] if k!="paid")
                assert r["paid"]==base["paid"]+r["membership"]
        if any(r["asks"] for r in arms.values()):
            tables["requested"].extend(arms.values())
        if any(r["old"]!=r["verdict"] for r in arms.values()):
            tables["new_judge"].extend(arms.values())
    for (draw,suite),group in sorted(groups.items()):
        start=dict(draw=draw,suite=suite,n=len(group))
        for m in METHODS:
            rows=[a[m] for a in group]
            totals={k:sum(r[k] for r in rows) for k in NUM[:-4]+["judge"]}
            tables["totals"].append(dict(start,method=m,
                checked=sum(r["verdict"]=="checked" for r in rows),
                wrong=sum(r["verdict"]=="wrong" for r in rows),
                old_checked=sum(r["old"]=="checked" for r in rows),
                old_wrong=sum(r["old"]=="wrong" for r in rows),
                asking=sum(bool(r["asks"]) for r in rows),
                received=sum(bool(r["answered"]) for r in rows),
                withdrawn=sum(r["status"]=="underdetermined" for r in rows),
                budget=sum(r["status"]=="budget" for r in rows),**totals))
        for a,b in combinations(METHODS,2):
            pairs=[(arms[a],arms[b]) for arms in group]
            moved={label+"_"+v:sum(x["verdict"]!=v==y["verdict"] for x,y in changes)
                   for label,changes in [("gain",pairs),("lost",[(y,x) for x,y in pairs])]
                   for v in ("checked","wrong")}
            tables["paired"].append(dict(start,before=a,after=b,**moved,
                decisions=sum(x["verdict"]!=y["verdict"] for x,y in pairs),
                changes=sum(x["program"]!=y["program"] for x,y in pairs),
                saved=sum(x["paid"]-y["paid"] for x,y in pairs),
                fewer_labels=sum(x["labels"]-y["labels"] for x,y in pairs)))
    out.mkdir(parents=True)
    for k,rows in tables.items():
        R["save"](out/(k+".tsv"),rows)


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    sub=p.add_subparsers(dest="action",required=True)
    for action,args in [("judge",("raw","dev","more","kernel","out")),("report",("cases","out"))]:
        cli=sub.add_parser(action)
        cli.add_argument("--sparse",action="store_true")
        for key in args:
            cli.add_argument(key,type=Path)
    opts=p.parse_args()
    if opts.sparse:
        DRAWS={"20271002":20271030,"20271016":20271106}
        METHODS=METHODS+["larger"]
    if opts.action=="judge":
        evaluate(opts)
    else:
        report(opts.cases,opts.out)
