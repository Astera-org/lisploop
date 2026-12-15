"""Check the three paired tests and separate work, verdicts and changed teachers."""
import argparse
import csv
from collections import defaultdict
from itertools import combinations
from pathlib import Path
import runpy

P=runpy.run_path(str(Path(__file__).with_name("step-run.py")))
COUNTERS = "paid total callback opened tested observed closed held fuel rows seen mismatch discarded".split()


def load(directory, modes):
    answer=defaultdict(dict)
    for name in P["NAMES"]:
        for key in P["KEYS"]:
            with (directory/(name+"-"+key+".tsv")).open(newline="") as f:
                for row in csv.DictReader(f,delimiter="\t"):
                    assert row["key"]==key and row["name"]==name
                    cap,i,mode=int(row["cap"]),int(row["id"]),row["mode"]
                    assert cap in (1000000,5000000) and 0<=i<192 and mode in modes
                    dest=answer[name,key,cap,i]
                    assert mode not in dest
                    fields=[k for k in row if k not in ("key","name","mode","verdict","calls")]
                    for k in fields:
                        row[k]=int(row[k])
                        assert row[k]>=0
                    assert row["verdict"] in ("checked","miss","wrong")
                    assert row["paid"]<=cap and row["total"]>=row["paid"]
                    assert row["mismatch"]<=row["seen"]
                    if mode=="ordinary":
                        assert not any(row[k] for k in ("mismatch","rows","seen","discarded"))
                    if mode=="prefix":
                        assert not row["discarded"]
                    dest[mode]=row
    assert len(answer)==len(P["NAMES"])*len(P["KEYS"])*384
    assert all(set(v)==set(modes) and len({r["width"] for r in v.values()})==1 for v in answer.values())
    return answer


def roll(rows):
    checked=lambda r:r["verdict"]=="checked"
    wrong=lambda r:r["verdict"]=="wrong"
    totals={k:sum(r[k] for r in rows) for k in COUNTERS}
    return dict(n=len(rows),checked=sum(map(checked,rows)),wrong=sum(map(wrong,rows)),
                used=sum(bool(r["calls"]) for r in rows),
                reached=sum(r["callback"]>0 for r in rows),affected=sum(r["rows"]>0 for r in rows),
                whole=sum(r["paid"]>=r["cap"] for r in rows),**totals)


def compare(pairs):
    out={}
    for name,val in (("gain","checked"),("err","wrong")):
        for direction in ("new","lost"):
            which=0 if direction=="lost" else 1
            ids=[p[which]["id"] for p in pairs
                 if p[which]["verdict"]==val!=p[1-which]["verdict"]]
            label=direction+"_"+name
            out[label]=len(ids)
            out["distinct_"+label]=len(set(ids))
    shared=[(a,b) for a,b in pairs if a["verdict"]==b["verdict"]=="checked"]
    constant=[(a,b) for a,b in pairs if a["verdict"]==b["verdict"]]
    saved=lambda data,key:sum(a[key]-b[key] for a,b in data)
    return dict(out,shared=len(shared),saved=saved(pairs,"paid"),
                shared_saved=saved(shared,"paid"),unchanged=saved(constant,"paid"),
                callback_saved=saved(pairs,"callback"),total_saved=saved(pairs,"total"),
                tested_less=sum(a["tested"]>b["tested"] for a,b in pairs),
                tested_more=sum(a["tested"]<b["tested"] for a,b in pairs))


def summarize(draw,table,tables,modes):
    groups=defaultdict(list)
    for (name,key,cap,i),d in sorted(table.items()):
        for run,mark in ((name,key),("all",key),("all","all")):
            groups[run,mark,cap].append(d)
        for a,b in combinations(modes,2):
            if d[a]["verdict"]!=d[b]["verdict"] or d[a]["calls"]!=d[b]["calls"]:
                tables["changes"].append(dict(draw=draw,name=name,key=key,cap=cap,id=i,
                    before=a,after=b,was=d[a]["verdict"],now=d[b]["verdict"],
                    previous=d[a]["paid"],next=d[b]["paid"],old_calls=d[a]["calls"],calls=d[b]["calls"]))
    for (name,key,cap),group in sorted(groups.items()):
        by=dict(draw=draw,name=name,key=key,cap=cap)
        for m in modes:
            tables["results"].append(dict(by,mode=m,**roll([d[m] for d in group])))
        for a,b in combinations(modes,2):
            tables["effects"].append(dict(by,before=a,after=b,**compare([(d[a],d[b]) for d in group])))


def main(o):
    if 'predicate' in o.modes:
        COUNTERS.extend(['replay','excluded'])
    out=defaultdict(list)
    for draw in o.draws:
        summarize(draw,load(o.inputs/draw,o.modes),out,o.modes)
    o.out.mkdir(exist_ok=True,parents=True)
    for name,rows in out.items():
        with (o.out/(name+".tsv")).open("w",newline="") as f:
            w=csv.DictWriter(f,fieldnames=rows[0],delimiter="\t",lineterminator="\n")
            w.writeheader()
            w.writerows(rows)


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("inputs",type=Path)
    p.add_argument("out",type=Path)
    p.add_argument("--draws",nargs="+",default=["dev","fresh"])
    p.add_argument("--modes",nargs="+",default=P["MODES"])
    main(p.parse_args())
