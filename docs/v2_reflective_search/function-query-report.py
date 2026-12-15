"""Verify paid finite-teacher outcomes. Compare repeated decisions and count distinct teachers."""
import argparse
from collections import defaultdict
import csv
from pathlib import Path
import runpy

Q = runpy.run_path(str(Path(__file__).with_name("function-query.py")))
NUM = "paid rounds labels oracle reconsider published matched skipped graphs overhead excluded judge".split()
METRICS = ("checked","wrong")
PAIRS = (("veto","sequential"), ("veto","target"), ("sequential","target"),
         ("target","graph"), ("graph","agreed"), ("agreed","variants"),
         ("target","variants"), ("veto","variants"))


def read(path, methods=Q["METHODS"]):
    data=defaultdict(dict)
    for name in Q["NAMES"]:
        with (path/(name+".tsv")).open(newline="") as file:
            for row in csv.DictReader(file, delimiter="\t"):
                i=int(row["id"])
                method=row["method"]
                group=data[name,i]
                assert row["name"]==name and 0<=i<192 and method in methods and method not in group
                assert row["verdict"] in ("miss",*METRICS)
                for key in NUM:
                    row[key]=int(row[key])
                    assert row[key]>=0
                assert row["paid"]<=5000000
                assert row["oracle"]+row["reconsider"]+row["overhead"]<=row["paid"]
                assert row["graphs"]<=row["matched"]<=row["published"]
                assert row["rounds"]<=8 and row["labels"]<=7 and row["rounds"]-1<=row["labels"]
                labels=[] if row["added"]=="nil" else list(map(int,row["added"].strip("()").split()))
                assert len(set(labels))==len(labels)==row["labels"] and all(0<=j<64 for j in labels)
                if method=="veto":
                    assert not labels and row["rounds"]==1
                if method=="sequential":
                    assert labels==list(range(len(labels)))
                if method not in ("agreed","variants"):
                    assert row["reconsider"]==0
                if method in ("veto","sequential","target"):
                    assert not any(row[k] for k in ("published","matched","graphs","skipped","overhead"))
                assert (row["status"]=="consistent")==(row["verdict"]!="miss")==(row["judge"]>0)
                assert row["status"] not in ("inconsistent","unverified")
                if row["judge"]:
                    assert row["program"]!="nil"
                group[method]=row
    assert len(data)==192*len(Q["NAMES"])
    assert all(set(row)==set(methods) for row in data.values())
    return data


def total(rows, key="paid"):
    return sum(r[key] for r in rows)


def summary(rows):
    return dict(n=len(rows),
                **{name:sum(r["verdict"]==name for r in rows) for name in METRICS},
                **{key:total(rows,key) for key in NUM},
                repeated=sum(r["rounds"]>1 for r in rows),
                revised=sum(r["winner"]=="reconsider" and r["verdict"]=="checked" for r in rows),
                budget=sum(r["paid"]==5000000 for r in rows),
                budget_review=sum(r["status"]=="budget" for r in rows),
                still_refuted=sum(r["status"]=="refuted" for r in rows))


def pair(pairs):
    shared=[(a,b) for a,b in pairs if a["verdict"]==b["verdict"]=="checked"]
    change={}
    for what in METRICS:
        for k,events in (("added",pairs), ("lost",[(b,a) for a,b in pairs])):
            ids=[a["id"] for a,b in events if a["verdict"]!=what==b["verdict"]]
            change[k+"_"+what]=len(ids)
            change[k+"_ids_"+what]=len(set(ids))
    return dict(n=len(pairs), **change, shared=len(shared),
                previous=sum(a["paid"] for a,b in shared), now=sum(b["paid"] for a,b in shared),
                saved=sum(a["paid"]-b["paid"] for a,b in pairs),
                shared_saved=sum(a["paid"]-b["paid"] for a,b in shared),
                judge_saved=sum(a["judge"]-b["judge"] for a,b in pairs),
                lower=sum(a["paid"]>b["paid"] for a,b in pairs),
                lower_ids=len({a["id"] for a,b in pairs if a["paid"]>b["paid"]}),
                higher_ids=len({a["id"] for a,b in pairs if a["paid"]<b["paid"]}),
                changed_ids=len({a["id"] for a,b in pairs if a["verdict"]!=b["verdict"]}),
                higher=sum(a["paid"]<b["paid"] for a,b in pairs),
                program=sum(a["program"]!=b["program"] for a,b in pairs),
                changed_labels=sum(a["added"]!=b["added"] for a,b in pairs))


def run(o):
    tables=defaultdict(list)
    for source in o.raw:
        cases=read(source)
        for name in ["all",*Q["NAMES"]]:
            group=[r for (key,_),r in sorted(cases.items()) if name=="all" or name==key]
            scope=dict(draw=source.name,name=name)
            for m in Q["METHODS"]:
                tables["totals"].append(dict(scope,method=m,**summary([r[m] for r in group])))
            for a,b in PAIRS:
                tables["pairs"].append(dict(scope,start=a,end=b,**pair([(r[a],r[b]) for r in group])))
        for (name,i),cases_by_method in sorted(cases.items()):
            for a,b in PAIRS:
                before,after=cases_by_method[a],cases_by_method[b]
                if (before["verdict"]!=after["verdict"] or
                    (a=="agreed" and before["paid"]!=after["paid"])):
                    tables["changes"].append(dict(draw=source.name,name=name,id=i,start=a,end=b,
                        was=before["verdict"],now=after["verdict"],
                        before=before["paid"],after=after["paid"],used=before["added"],new=after["added"],
                        old_winner=before["winner"],winner=after["winner"]))
    o.out.mkdir(parents=True, exist_ok=True)
    for name,rows in tables.items():
        with (o.out/(name+".tsv")).open("w",newline="") as f:
            w=csv.DictWriter(f,rows[0].keys(),delimiter="\t",lineterminator="\n")
            w.writeheader()
            w.writerows(rows)


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("raw",type=Path,nargs="+")
    p.add_argument("--out",type=Path,required=True)
    run(p.parse_args())
