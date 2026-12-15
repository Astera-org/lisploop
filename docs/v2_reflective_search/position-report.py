"""Verify and compare the anonymous position trials. No access to the learner."""
from collections import defaultdict
from hashlib import sha256
from itertools import combinations
from pathlib import Path
import argparse
import csv

ARMS=("factor-coupled","position-single","position-direct","position")
COUNTS="search paid positions arms sites gate residue cover judge".split()
TENSORS=("given.sexp","judge.sexp","description.tsv")
CONTRACTS=("solve","defined","total")


def read(path):
    with path.open() as f:
        return list(csv.DictReader(f,delimiter="\t"))


def save(path,values):
    if values:
        with path.open("x") as f:
            writer=csv.DictWriter(f,list(values[0]),delimiter="\t",lineterminator="\n")
            writer.writeheader()
            writer.writerows(values)


def load(folder,arm,meta):
    rows=read(folder/(arm+".tsv"))
    assert len(rows)==len(meta)==96
    fits=(folder/(arm+".sexp")).read_text().splitlines()
    assert len(fits)==len(rows)
    for i,(row,info) in enumerate(zip(rows,meta)):
        assert fits[i].startswith(f"({i} {info['rank']} :method :{arm} ")
        assert row["method"]==arm and row["id"]==info["id"]==str(i)
        assert row["rank"]==info["rank"] and 1<=int(row["rank"])<=3
        for k in COUNTS+["short","long"]:
            row[k]=int(row[k])
        assert row["status"]!="unverified" and 0<=row["positions"]<=row["search"]<=5000000
        assert row["search"]<=row["paid"] and min(row[k] for k in COUNTS)>=0
        assert row["verdict"]==("miss" if row["status"]!="solved"
                               else "checked" if row["short"]==row["long"]==0 else "wrong")
        for k in ("short","long"):
            assert (row[k]==-1 if row["program"]=="nil" else 0<=row[k]<=12)
        row["family"]=info["family"]
        row["setting"]=info["setting"]
    return rows


def parts(rows):
    by=defaultdict(list)
    for i,r in enumerate(rows):
        for k in ("all","rank-"+r["rank"],r["family"]):
            by[k].append(i)
    return by


def overview(rows):
    return dict(n=len(rows),
                checked=sum(r["verdict"]=="checked" for r in rows),
                wrong=sum(r["verdict"]=="wrong" for r in rows),
                short_only=sum(r["verdict"]=="wrong" and not r["short"] for r in rows),
                withheld=sum(r["status"]=="underdetermined" for r in rows),
                passing_withheld=sum(r["status"]=="underdetermined" and r["short"]==r["long"]==0
                                     for r in rows),
                with_program=sum(r["program"]!="nil" for r in rows),
                partial=sum(r["status"]=="partial" for r in rows),
                attempt=sum(r["arms"]>0 for r in rows),
                features=sum(r["sites"]>0 for r in rows),
                tests=sum(r["gate"]>0 for r in rows),
                covers=sum(r["cover"]>0 for r in rows),
                **{k:sum(r[k] for r in rows) for k in COUNTS})


def paired(pairs):
    mutual=[(a,b) for a,b in pairs if a["verdict"]==b["verdict"]=="checked"]
    both=[(a,b) for a,b in pairs if a["program"]==b["program"]]
    return dict(n=len(pairs),mutual=len(mutual),
                gains=sum(a["verdict"]!="checked"==b["verdict"] for a,b in pairs),
                losses=sum(b["verdict"]!="checked"==a["verdict"] for a,b in pairs),
                added_errors=sum(a["verdict"]!="wrong"==b["verdict"] for a,b in pairs),
                removed_errors=sum(b["verdict"]!="wrong"==a["verdict"] for a,b in pairs),
                same_program=len(both),
                common_before=sum(a["paid"] for a,b in mutual),
                common_after=sum(b["paid"] for a,b in mutual),
                search_saved=sum(a["search"]-b["search"] for a,b in pairs),
                saved=sum(a["paid"]-b["paid"] for a,b in pairs))


def compare(tables,which,left,right,x,y,by,contract=False):
    for group,ix in by.items():
        pairs=[(x[i],y[i]) for i in ix]
        row=dict(**which,group=group,before=left,after=right,**paired(pairs))
        tables["paired"].append(row)
        if group!="all":
            continue
        for a,b in pairs:
            if contract:
                for k in ("search","positions","arms","sites","gate","residue","cover",
                          "program","size","short","long","winner"):
                    assert a[k]==b[k],(which,left,right,a["id"],k,a[k],b[k])
            if any(a[k]!=b[k] for k in ("verdict","program","status","rival")):
                tables["changes"].append(dict(**which,before=left,after=right,id=a["id"],
                    family=a["family"],rank=a["rank"],old=a["verdict"],new=b["verdict"],
                    earlier=a["status"],later=b["status"],first=a["program"],second=b["program"],
                    other=a["rival"],next_rival=b["rival"],old_paid=a["paid"],new_paid=b["paid"]))


def summary(o):
    out=o.summary
    out.mkdir(parents=True)
    tables=defaultdict(list)
    for d in sorted(o.raw.iterdir()):
        if not d.is_dir():
            continue
        draw=d.name
        inputs=o.data/draw
        for name in TENSORS:
            tables["inputs"].append(dict(draw=draw,name=name,sha=sha256((inputs/name).read_bytes()).hexdigest()))
        meta=read(inputs/"description.tsv")
        by=parts(meta)
        rows={}
        for name in sorted(p.name for p in d.iterdir() if p.is_dir()):
            local=d/name
            build,contract=name.split("_")
            assert contract in CONTRACTS
            rows[name]={arm:load(local,arm,meta) for arm in ARMS}
            for arm,data in rows[name].items():
                for group,ix in by.items():
                    tables["totals"].append(dict(draw=draw,method=name,arm=arm,group=group,
                                                 **overview([data[i] for i in ix])))
            for a,b in combinations(ARMS,2):
                compare(tables,dict(draw=draw,contrast="arm",fixed=name),a,b,rows[name][a],rows[name][b],by)
        for x,y in combinations(rows,2):
            left,right=x.split("_"),y.split("_")
            same=left[0]==right[0]
            if not same and left[1]!=right[1]:
                continue
            if same:
                first,last=sorted((x,y),key=lambda n:CONTRACTS.index(n.split("_")[1]))
            else:
                sequence=["fibreMap","earlySites","wholeDomain"]
                first,last=sorted((x,y),key=lambda n:sequence.index(n.split("_")[0]))
            for arm in ARMS:
                compare(tables,dict(draw=draw,contrast="review" if same else "build",fixed=arm),
                        first,last,rows[first][arm],rows[last][arm],by,same)
    for name,values in tables.items():
        save(out/(name+".tsv"),values)


if __name__=="__main__":
    cli=argparse.ArgumentParser(description=__doc__)
    for label in ("data","raw","summary"):
        cli.add_argument(label,type=Path)
    summary(cli.parse_args())
