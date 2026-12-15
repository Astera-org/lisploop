"""Check controlled changes to the demand tree against ordinary execution."""
from collections import defaultdict
from itertools import combinations
from pathlib import Path
import argparse
import csv
import re

DEFAULTS=["plain","test","ask"]
COUNTS={"last":128,"trace":128,"call":96,"each":96,"fold":96}
FAMILIES={"pairs":["call","each","fold"], "recurrences":["last","trace"]}
COUNTERS="work total errors judge cost opened tested hits fuel claims replays excluded asked premise classes edges".split()


def read(path):
    with path.open(newline="") as file:
        return list(csv.DictReader(file,delimiter="\t"))


def save(path,data):
    if not data:
        return
    with path.open("w",newline="") as file:
        w=csv.DictWriter(file,list(data[0]),delimiter="\t",lineterminator="\n")
        w.writeheader()
        w.writerows(data)


def check_small(o,out):
    rows=defaultdict(list)
    for policy in o.methods:
        d=dict(method=policy)
        for panel,n,k in (("demand-check",20,9),("joint-check",18,9),("retained-check",28,6)):
            tests=read(o.proof/(panel+"-"+policy+".tsv"))
            assert len(tests)==n
            key=[list(x.values())[:k] for x in tests]
            if rows[panel]:
                assert rows[panel][0]==key
            rows[panel].append(key)
            for v in ("comparisons","checks","fits","misses","paid","reset","kept"):
                if v in tests[0]:
                    d[panel.split("-")[0]+"_"+v]=sum(int(x[v]) for x in tests)
        summary=(o.proof/("retained-invalidation-"+policy+".tsv")).read_text().splitlines()
        if rows["invalidate"]:
            assert rows["invalidate"][0]==summary[:-1]
        rows["invalidate"].append(summary[:-1])
        d["cutoffs"]=int(re.fullmatch(r"checked all (\d+) cutoffs, .*",summary[-1])[1])
        out["proof"].append(d)


def decisions(source,modes):
    for suite,parts in FAMILIES.items():
        data=defaultdict(dict)
        for mode in modes:
            for r in read(source/(suite+"-"+mode+".tsv")):
                part,i=r["suite"],int(r["id"])
                assert part in parts and 1<=i<=COUNTS[part]
                assert mode==r["method"] and r["verdict"] in ("miss","wrong","checked")
                for name in COUNTERS:
                    r[name]=int(r[name])
                    assert r[name]>=0
                assert r["work"]<=5000000 and r["work"]<=r["total"]
                assert r["excluded"]+r["asked"]<=r["replays"]
                assert bool(r["errors"])==(r["verdict"]=="wrong")
                assert (r["status"]=="solved")==(r["verdict"]!="miss")
                if mode=="plain":
                    assert not r["replays"] and not r["claims"] and not r["premise"]
                if mode=="test":
                    assert not r["asked"]
                grp=data[part,i]
                assert mode not in grp
                grp[mode]=r
        assert len(data)==sum(COUNTS[p] for p in parts)
        for key,grp in sorted(data.items()):
            assert set(grp)==set(modes)
            yield key,grp


def summarize(o,source,out):
    split=defaultdict(list)
    for (part,i),group in decisions(source,o.methods):
        for key in (part,"all"):
            split[key].append(group)
        for a,b in combinations(o.methods,2):
            before,after=group[a],group[b]
            if any(before[k]!=after[k] for k in ("verdict","program")):
                out["changes"].append(dict(draw=source.name,suite=part,id=i,start=a,end=b,
                            was=before["verdict"],now=after["verdict"],
                            old=before["program"],new=after["program"],
                            previous=before["work"],paid=after["work"]))
    for key,group in split.items():
        scope=dict(draw=source.name,suite=key,n=len(group))
        for m in o.methods:
            out["totals"].append(dict(scope,method=m,
                checked=sum(r[m]["verdict"]=="checked" for r in group),
                wrong=sum(r[m]["verdict"]=="wrong" for r in group),
                reached=sum(r[m]["replays"]>0 for r in group),
                **{name:sum(r[m][name] for r in group) for name in COUNTERS}))
        for a,b in combinations(o.methods,2):
            pairs=[(r[a],r[b]) for r in group]
            changes={k+"_"+v:sum(x["verdict"]!=v==y["verdict"] for x,y in sides)
                     for k,sides in (("gained",pairs),("lost",[(y,x) for x,y in pairs]))
                     for v in ("checked","wrong")}
            same=[(x,y) for x,y in pairs if x["verdict"]==y["verdict"]=="checked"]
            out["paired"].append(dict(scope,start=a,end=b,**changes,shared=len(same),
                 cheaper=sum(x["work"]>y["work"] for x,y in pairs),
                 dearer=sum(x["work"]<y["work"] for x,y in pairs),
                 saved=sum(x["work"]-y["work"] for x,y in pairs),
                 paid_saved=sum(x["total"]-y["total"] for x,y in pairs),
                 prior=sum(x["work"] for x,y in same),new=sum(y["work"] for x,y in same),
                 shared_saved=sum(x["work"]-y["work"] for x,y in same),
                 unchanged_saved=sum(x["work"]-y["work"] for x,y in pairs if x["verdict"]==y["verdict"])))


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("source",type=Path,nargs="+")
    p.add_argument("--proof",type=Path)
    p.add_argument("--methods",nargs="+",default=DEFAULTS)
    p.add_argument("--out",type=Path,required=True)
    o=p.parse_args()
    tables=defaultdict(list)
    if o.proof:
        check_small(o,tables)
    for src in o.source:
        summarize(o,src,tables)
    o.out.mkdir(parents=True,exist_ok=True)
    for k,rows in tables.items():
        save(o.out/(k+".tsv"),rows)
