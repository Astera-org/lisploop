"""Compute the part of cross-trace review paid and resolved by a finite teacher."""
import argparse
from collections import defaultdict
from itertools import combinations
from pathlib import Path
import runpy

P=runpy.run_path(str(Path(__file__).with_name("row-report.py")))
MODES=("base","spent","review")
NUM="paid judge errors labels rounds oracle reconsider graphs different".split()


def read(root,modes=MODES):
    seen=defaultdict(dict)
    for source,parts in P["FAMILIES"].items():
        for r in P["read"](root/(source+".tsv")):
            s=r["suite"]
            i=int(r["id"])
            m=r["method"]
            assert s in parts and 1<=i<=P["COUNTS"][s]
            assert m in MODES and m not in seen[s,i]
            for k in NUM:
                r[k]=int(r[k])
                assert r[k]>=0
            assert r["oracle"]+r["reconsider"]<=r["paid"]<=5000000
            assert r["rounds"]<=8 and r["rounds"]-1<=r["labels"]<=7
            ids=[] if r["added"]=="nil" else list(map(int,r["added"].strip("()").split()))
            assert len(ids)==len(set(ids))==r["labels"] and all(0<=v<32 for v in ids)
            assert r["status"] not in ("unverified","inconsistent")
            assert r["verdict"]==("miss" if r["status"]!="consistent" else "wrong" if r["errors"] else "checked")
            if r["status"]=="consistent":
                assert r["program"]!="nil" and r["rival"]=="nil" and r["judge"]>0
            seen[s,i][m]=r
    assert len(seen)==sum(P["COUNTS"].values()) and all(set(g)==set(modes) for g in seen.values())
    return seen


def run(o):
    results=defaultdict(list)
    for name in ("fixed","increasing"):
        groups=defaultdict(list)
        for (s,i),jobs in sorted(read(o.data/("oracle-"+name)).items()):
            for label in (s,"all"):
                groups[label].append(jobs)
            for a,b in combinations(MODES,2):
                x,y=jobs[a],jobs[b]
                if any(x[k]!=y[k] for k in ("program","rival","verdict","status","added")):
                    results["changes"].append(dict(order=name,suite=s,id=i,start=a,end=b,
                        before=x["verdict"],now=y["verdict"],old=x["status"],status=y["status"],
                        prior=x["paid"],paid=y["paid"],rows=x["added"],new_rows=y["added"],
                        old_program=x["program"],program=y["program"],alternative=y["rival"]))
        for label,group in groups.items():
            key=dict(order=name,suite=label,n=len(group))
            for m in MODES:
                results["totals"].append(dict(key,mode=m,
                    checked=sum(r[m]["verdict"]=="checked" for r in group),
                    wrong=sum(r[m]["verdict"]=="wrong" for r in group),
                    reconsidered=sum(r[m]["winner"]=="reconsider" for r in group),
                    **{k:sum(r[m][k] for r in group) for k in NUM}))
            for a,b in combinations(MODES,2):
                pairs=[(r[a],r[b]) for r in group]
                changes={kind+"_"+v:sum(x["verdict"]!=v==y["verdict"] for x,y in cases)
                         for kind,cases in (("added",pairs),("lost",[(y,x) for x,y in pairs]))
                         for v in ("checked","wrong")}
                shared=[(x,y) for x,y in pairs if x["verdict"]==y["verdict"]=="checked"]
                results["paired"].append(dict(key,before=a,after=b,**changes,shared=len(shared),
                    new_labels=sum(x["added"]!=y["added"] for x,y in pairs),
                    more=sum(y["paid"]-x["paid"] for x,y in pairs),
                    shared_more=sum(y["paid"]-x["paid"] for x,y in shared)))
    o.out.mkdir(parents=True,exist_ok=True)
    for k,v in results.items():
        P["save"](o.out/(k+".tsv"),v)


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    for name in ("data","out"):
        p.add_argument(name,type=Path)
    run(p.parse_args())
