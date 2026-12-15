"""Pair later outcomes and selection prices without reading new questions in the fitter."""
from collections import defaultdict
from hashlib import sha256
from pathlib import Path
from shutil import copyfile
from itertools import product
import argparse
import runpy

HERE=Path(__file__).resolve().parent
X=runpy.run_path(str(HERE/"scope-data.py"))
S=runpy.run_path(str(HERE/"scope-fit.py"))
RUNS,ARMS=X["RUNS"],S["ARMS"]
rows,write=X["rows"],X["write"]
RANK=X["RANK"]
COST=("trials","dictionary","learn","compare")
SKIP={"cpu","seconds","allocated","restore-seconds","prepare-seconds"}


def normalize(r):
    return {k:v for k,v in r.items() if k not in SKIP}


def improves(a,b):
    ranks=[RANK[x["verdict"]]-RANK[y["verdict"]] for x,y in zip(a,b)]
    sums=[int(y["paid"])-int(x["paid"]) for x,y in zip(a,b)]
    strict=sum(c for c,x,y in zip(sums,a,b) if x["verdict"]==y["verdict"]=="checked")
    return min(ranks)>=0 and (max(ranks)>0 or (sum(sums)>0 and strict>0))


def screen(folder,k,evidence):
    features,stats=X["lookup"](evidence/k)
    X["check_panel"](folder,features)
    selected={r["arm"]:{m:int(c) for m,c in r.items() if m!="arm"}
              for r in rows(folder/"selection.tsv")}
    assert tuple(selected)==ARMS
    prices=defaultdict(list)
    policies=defaultdict(list)
    for r in rows(folder/"screen.tsv"):
        prices[r.pop("arm")].append(r)
    for r in rows(folder/"policies.tsv"):
        policies[r.pop("arm")].append(r)
    for arm,p in selected.items():
        xs=prices[arm]
        assert [int(x["index"]) for x in xs]==list(range(24))
        assert p["search"]==sum(int(x["paid"]) for x in xs)<=p["compare"]
        assert p["right"]==sum(x["verdict"]=="checked" for x in xs)
        assert p["wrong"]==sum(x["verdict"]=="wrong" for x in xs)
        assert [r["name"] for r in policies[arm]]==list(features)
        assert p["guards"]==sum(r["test"]!="nil" for r in policies[arm])
        assert p["lexical"]==sum(int(r["word"]) for r in policies[arm])
        if arm not in ("clear","old"):
            assert p["trials"]>0 and p["learn"]>=p["labels"]>0
            assert p["dictionary"]==(stats["vocab"] if arm.endswith("-words") else 0)
            assert p["over-old"]==improves(xs,prices["old"])
        assert p["over-clear"]==improves(xs,prices["clear"])
    assert not selected["clear"]["guards"]
    return selected,policies,prices


def service(folder,arm,base,decisions):
    path=folder/arm
    assert (path/"checked").read_text()==sha256((path/"tasks.tsv").read_bytes()).hexdigest()
    cfg,=rows(path/"setup.tsv")
    assert not cfg["removed"] and cfg["names"].split(",")==[x["name"] for x in decisions]
    assert int(cfg["restore-cells"])==int(cfg["vocab-cells"])==(base["dictionary"] if base["lexical"] else 0)
    items=[normalize(row) for row in rows(path/"tasks.tsv")]
    assert [r["task"] for r in items]==[f"{s}-{i:05d}" for s in ("transfer","shift") for i in range(128)]
    for r in items:
        assert (r["status"]=="solved")==(r["verdict"]!="miss")
        assert r["status"]!="unverified" and r["verdict"] in RANK
        assert r["d-unverified"]==r["c-unverified"]=="0"
        assert 0<=int(r["search"])<=5000000
        assert min(int(r["verification"]),int(r["judge"]))>=0
        assert set(r["used"].split(","))<=set(cfg["names"].split(","))|{""}
        r["paid"]=int(r["search"])+int(r["verification"])
    return items


def compare(key,info,old,new,movers):
    metrics=dict(n=len(old),before=0,checked=0,was_wrong=0,wrong=0,gain=0,loss=0,
                 err_gain=0,err_drop=0,common=0,changed=0,price0=0,paid=0,saved=0,common_saved=0,
                 changed_search=0,judge=0,verification=0,reserve=0)
    for a,b in zip(old,new):
        assert a["task"]==b["task"]
        w,z=a["verdict"],b["verdict"]
        metrics["before"]+=w=="checked"
        metrics["checked"]+=z=="checked"
        metrics["was_wrong"]+=w=="wrong"
        metrics["wrong"]+=z=="wrong"
        metrics["gain"]+=w!="checked" and z=="checked"
        metrics["loss"]+=w=="checked" and z!="checked"
        metrics["err_gain"]+=w!="wrong" and z=="wrong"
        metrics["err_drop"]+=w=="wrong" and z!="wrong"
        metrics["changed_search"]+=a["search"]!=b["search"]
        metrics["price0"]+=a["paid"]
        metrics["paid"]+=b["paid"]
        metrics["judge"]+=int(b["judge"])
        metrics["verification"]+=int(b["verification"])
        metrics["reserve"]+=int(b["reserve"])
        metrics["saved"]+=a["paid"]-b["paid"]
        if w==z=="checked":
            metrics["common"]+=1
            metrics["common_saved"]+=a["paid"]-b["paid"]
        if w!=z or a["program"]!=b["program"]:
            metrics["changed"]+=1
            if movers is not None:
                movers.append(dict(run=key,**info,task=a["task"],earlier=w,later=z,paid0=a["paid"],paid=b["paid"],
                                   calls0=a["used"],calls=b["used"],winner0=a["winner"],winner=b["winner"]))
    return metrics


def analyze(raw,evidence,dest,keys=RUNS):
    selections,exposures,movers=[],[],[]
    for key in keys:
        path=raw/key
        sel,pol,prices=screen(path,key,evidence)
        idx={r["arm"]:r for r in rows(path/"states.tsv")}
        assert tuple(idx)==ARMS
        ss={}
        for arm in ARMS:
            assert idx[arm]["key"]==key and idx[arm]["sha"]==idx[idx[arm]["use"]]["sha"]
            ss[arm]=service(path,idx[arm]["use"],sel[arm],pol[arm])
            for same in ss:
                if pol[same]==pol[arm]:
                    assert ss[same]==ss[arm] and prices[same]==prices[arm]
            selections.append(dict(run=key,arm=arm,**sel[arm]))
        pairs=[("clear",a) for a in ARMS]+[("old",a) for a in ARMS[2:]]
        pairs += [("solver",a) for a in ARMS[3:]]+[(a,a+"-words") for a in ("balance","separate")]
        for ref,opt in pairs:
            for mode in ("always","selected") if ref in ("clear","old") and opt in ARMS[2:] else ("always",):
                kept=mode=="always" or bool(sel[opt]["over-"+ref])
                pick=opt if kept else ref
                cost=(sum(sel[opt][f] for f in COST)+sel[ref]["compare"] if opt in ARMS[2:] else 0)
                guard=sel[pick]
                reload=guard["dictionary"] if guard["lexical"] else 0
                for block,cut in [("both",slice(None)),("transfer",slice(128)),("shift",slice(128,None))]:
                    info=dict(mode=mode,ref=ref,arm=opt,block=block)
                    metrics=compare(key,info,ss[ref][cut],ss[pick][cut],
                                    movers if mode=="always" and block=="both" else None)
                    exposures.append(dict(run=key,**info,kept=int(kept),learning=cost,restore=reload,
                                          guards=guard["guards"],word_tests=guard["lexical"],**metrics))
    totals={}
    for r in exposures:
        fields=("mode","ref","arm","block")
        group=tuple(r[f] for f in fields)
        t=totals.setdefault(group,{f:r[f] for f in fields})
        for f,x in r.items():
            if f not in fields and f!="run":
                t[f]=t.get(f,0)+x
    dest.mkdir(parents=True)
    write(dest/"totals.tsv",list(totals.values()))
    write(dest/"cases.tsv",exposures)
    write(dest/"changes.tsv",movers)
    write(dest/"proposals.tsv",selections)


def archive(source,dest):
    for key in RUNS:
        base=source/key
        out=dest/key
        out.mkdir(parents=True)
        for f in ["states.tsv","trials.sexp","selection.tsv","policies.tsv","screen.tsv"]:
            copyfile(base/f,out/f)
        for arm in set(r["use"] for r in rows(out/"states.tsv")):
            (out/arm).mkdir()
            for f in ("tasks.tsv","setup.tsv","checked"):
                copyfile(base/arm/f,out/arm/f)


def replay(source,reference,keys):
    for k in keys:
        for f in ("states.tsv","trials.sexp","selection.tsv","policies.tsv","screen.tsv"):
            assert (source/k/f).read_bytes()==(reference/k/f).read_bytes(), (k,f)
        for arm in set(r["use"] for r in rows(reference/k/"states.tsv")):
            for f in ("tasks.tsv","setup.tsv"):
                def table(root):
                    return [normalize(r) for r in rows(root/k/arm/f)]
                assert table(source)==table(reference), (k,arm,f)


if __name__=="__main__":
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument("raw",type=Path)
    cli.add_argument("dest",type=Path)
    cli.add_argument("--evidence",type=Path,default=HERE/"results/scope-evidence")
    cli.add_argument("--archive",type=Path)
    cli.add_argument("--replay",type=Path)
    cli.add_argument("--runs",nargs="+",choices=RUNS,default=RUNS)
    o=cli.parse_args()
    analyze(o.raw,o.evidence,o.dest,o.runs)
    if o.replay:
        replay(o.raw,o.replay,o.runs)
    if o.archive:
        assert list(o.runs)==list(RUNS)
        archive(o.raw,o.archive)

