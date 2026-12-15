"""Measure the change to a complete solver over each new paired sample."""
from collections import defaultdict
from itertools import combinations
from pathlib import Path
import argparse
import runpy

D=Path(__file__).resolve().parent
R=runpy.run_path(str(D/"trace-review.py"))
O=runpy.run_path(str(D/"trace-oracle.py"))
MODES=("prior","base","spent","review")


def compared(root,method):
    read=R["read"] if method=="review" else O["read"]
    orig=dict(read(root/("prior-"+method),modes=["base"]))
    current=dict(read(root/("current-"+method)))
    assert orig.keys()==current.keys()
    for key,methods in sorted(current.items()):
        yield key,dict(prior=orig[key]["base"],**methods)


def report(o):
    result=defaultdict(list)
    for draw in ("20270814","20270828"):
        for method in ("review","oracle"):
            cases=defaultdict(list)
            for (suite,i),arms in compared(o.raw/draw,method):
                for key in (suite,"all"):
                    cases[key].append(arms)
                for before,after in combinations(MODES,2):
                    x,y=arms[before],arms[after]
                    if any(x.get(k)!=y.get(k) for k in ("program","status","rival","verdict","added")):
                        result["changes"].append(dict(draw=draw,trial=method,suite=suite,id=i,start=before,end=after,
                            was=x["verdict"],now=y["verdict"],old_status=x["status"],status=y["status"],
                            previous=x["paid"],paid=y["paid"],errors=y["errors"],rival_errors=y.get("rival_errors",""),
                            old_program=x["program"],program=y["program"],old_rival=x["rival"],rival=y["rival"],
                            old_added=x.get("added",""),added=y.get("added","")))
            for part,group in cases.items():
                key=dict(draw=draw,trial=method,suite=part,n=len(group))
                for m in MODES:
                    rows=[g[m] for g in group]
                    result["totals"].append(dict(key,mode=m,
                        checked=sum(r["verdict"]=="checked" for r in rows),
                        wrong=sum(r["verdict"]=="wrong" for r in rows),
                        rivals=sum(r["rival"]!="nil" for r in rows),
                        reconsidered=sum(r["winner"]=="reconsider" for r in rows),
                        different=sum(bool(r["different"]) for r in rows),
                        **{k:sum(r[k] for r in rows) if k in rows[0] else "" for k in
                           ("work","paid","judge","errors","stopped","labels","oracle","graphs")}))
                for a,b in combinations(MODES,2):
                    pairs=[(g[a],g[b]) for g in group]
                    shared=[(x,y) for x,y in pairs if x["verdict"]==y["verdict"]=="checked"]
                    moved={kind+"_"+v:sum(x["verdict"]!=v==y["verdict"] for x,y in events)
                           for kind,events in (("added",pairs),("lost",[(b,a) for a,b in pairs]))
                           for v in ("checked","wrong")}
                    result["paired"].append(dict(key,start=a,end=b,**moved,common=len(shared),
                        decisions=sum(x["verdict"]!=y["verdict"] for x,y in pairs),
                        programs=sum(x["program"]!=y["program"] for x,y in pairs),
                        labels=sum(x.get("added")!=y.get("added") for x,y in pairs),
                        saved=sum(x["paid"]-y["paid"] for x,y in pairs),
                        old_common=sum(x["paid"] for x,y in shared),
                        common_saved=sum(x["paid"]-y["paid"] for x,y in shared)))
    o.out.mkdir(parents=True,exist_ok=True)
    for name,table in result.items():
        R["R"]["save"](o.out/(name+".tsv"),table)


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("raw",type=Path)
    p.add_argument("out",type=Path)
    report(p.parse_args())
