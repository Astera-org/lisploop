"""Check isolated additions on the paired, frozen X5 module panels."""
from argparse import ArgumentParser
from collections import Counter
import csv
from pathlib import Path
import re
import runpy

HERE=Path(__file__).resolve().parent
CONFIG=runpy.run_path(str(HERE/"late.py"))
P=runpy.run_path(str(HERE/"release-path.py"))
read,write=P["read"],P["write"]
SCORE={"miss":0,"wrong":-1,"checked":1}


def items(s):
    return s.split(",") if s else []


def states(path):
    def snapshot(key):
        return P["entries"](path/"score"/key/"info")
    first,last=snapshot("h01"),snapshot("h10")
    assert list(first)==list(last)[:len(first)]
    raw=(path/"h10.sexp").read_text()
    params=re.findall(r":name (disc\d+) :params (.*?) :returns (.*?) :program ",raw)
    assert [nm for nm,_,_ in params]==list(last)
    current={role:[nm for nm,r in last.items() if int(r[role])] for role in ("witness","general")}
    for key in current:
        assert current[key]==[n for n,r in first.items() if int(r[key])]
    additions=[]
    for nm,args,out in params:
        if nm in first:
            continue
        assert int(last[nm]["hour"])>1 and not int(last[nm]["active"])
        if last[nm]["kind"]!="replay" and ":fn" not in args+out:
            additions.append(("witness",nm))
        additions.append(("general",nm))
    assert len(additions)>=len(last)-len(first)>0
    jobs=read(path/"score"/"h10"/"info"/"jobs.tsv")
    events={}
    with (path/"events.sexp").open() as f:
        for job,line in zip(jobs,f):
            if job["kind"]!="campaign":
                continue
            event=P["properties"](line)
            assert event[":step"]==int(job["step"])
            d=P["record"](event[":details"])
            for n in d[":proposed"]:
                assert n not in events
                events[n]=dict(campaign=event[":step"],voted=int(any(n in g for g in d[":groups"])))
    for n,r in last.items():
        r["event"]=events.get(n,dict(campaign="",voted=0))
        j=jobs[int(r["step"])-1]
        assert int(j["step"])==int(r["step"])
        r["source"]=j["kind"]
    return current,last,additions


def check(last,base,offers,row,cap):
    assert int(row["cap"])==cap
    assert items(row["roles"])==[r for r,k in offers]
    assert items(row["names"])==[k for r,k in offers]
    for role,prior in base.items():
        need=set(prior)
        for r,k in offers:
            if r==role:
                need.add(k)
                need.update(items(last[k]["deps"]))
        assert items(row[role])==[k for k in last if k in need]
    calls=list(map(int,items(row["use"])))
    costs=list(map(int,items(row["search"])))
    outcomes=[SCORE[k] for k in items(row["verdicts"])]
    assert len(costs)==len(outcomes)==len(calls)==64
    assert all(q in (0,1,2) and (not q or (offers and outcomes[i]==1)) for i,q in enumerate(calls))
    assert all(0<=c<=cap for c in costs)
    assert int(row["work"])>=sum(costs)
    return outcomes,costs,calls


def compare(prior,entry,row,**meta):
    old,before,_=prior
    new,after,calls=entry
    delta=[v-u for u,v in zip(old,new,strict=True)]
    common=sum(a-b for i,(a,b) in enumerate(zip(before,after)) if old[i]==new[i]==1)
    saved=sum(before)-sum(after)
    ok=min(delta)>=0 and (max(delta)>0 or (saved>0 and common>0))
    assert int(ok)==int(row["pass"])
    stats=dict(base=old.count(1),baseline_wrong=old.count(-1),checked=new.count(1),wrong=new.count(-1),
               gain=sum(a!=1==b for a,b in zip(old,new)), loss=sum(a==1!=b for a,b in zip(old,new)),
               regressions=sum(t<0 for t in delta), improvements=sum(t>0 for t in delta),
               used=calls.count(2), helpers_only=calls.count(1),
               gained_with_use=sum(t>0 and q==2 for t,q in zip(delta,calls)),
               prior_search=sum(before),search=sum(after),common_saved=common, saved=saved, passes=int(ok),
               used_and_passes=int(ok and 2 in calls),
               work=int(row["work"]),cpu_s=round(float(row["cpu"].replace("d","e")),6),
               wall_s=round(float(row["wall"].replace("d","e")),6))
    return dict(meta,**stats)


def examine(o,name,cap,source):
    current,last,additions=source
    data=read(o.raw/str(cap)/(name+".tsv"))
    if o.reference:
        ref=read(o.reference/str(cap)/(name+".tsv"))
        for a,b in zip(data,ref,strict=True):
            assert all(a[k]==b[k] for k in a if k not in ("wall","cpu"))
    assert len(data)==len(additions)+2
    assert data[0]["label"]=="base" and data[-1]["label"]=="cohort"
    prior=check(last,current,[],data[0],cap)
    def one(label,offers,row):
        origin=dict(birth="",job="",source="",campaign="",voted="")
        if label=="single":
            r=last[offers[0][1]]
            origin.update(birth=r["hour"],job=r["step"],source=r["source"],**r["event"])
        return compare(prior,check(last,current,offers,row,cap),row,run=name,cells=cap,label=label,
                       view=row["roles"],names=row["names"],n=len(offers),**origin)
    rows=[one("base",[],data[0])]
    combined=[]
    for change,r in zip(additions,data[1:-1],strict=True):
        assert r["label"]=="single"
        q=one("single",[change],r)
        if q["used_and_passes"]:
            combined.append(change)
        rows.append(q)
    rows.append(one("cohort",combined,data[-1]))
    if not combined:
        assert check(last,current,[],data[-1],cap)==prior
    return rows

def score(rows,**meta):
    result = Counter(comparisons=len(rows))
    for x in rows:
        result.update(direct=int(x["used"]>0), paid_use=int(x["used"]>0 and x["saved"]>0),
                       helper_only=int(x["helpers_only"]>0 and x["used"]==0),
                       improved=int(x["improvements"]>0), hurt=int(x["regressions"]>0),
                       passes=x["passes"], passes_by_use=x["used_and_passes"],
                       wins_direct=x["gained_with_use"], used_tasks=x["used"],
                       paid=x["work"],wall_s=x["wall_s"],cpu_s=x["cpu_s"])
    for k in ("wall_s","cpu_s"):
        result[k]=round(result[k],3)
    return dict(meta,names=len({(r["run"],r["names"]) for r in rows}),**result)


def summarize(o):
    o.out.mkdir(parents=True,exist_ok=True)
    rows=[]
    for name in o.names:
        source=states(o.kernel/"gates"/"results"/name)
        for cap in o.cells:
            rows.extend(examine(o,name,cap,source))
    singles=[r for r in rows if r["label"]=="single"]
    if set(o.names)==set(CONFIG["NAMES"]):
        assert len({(r["run"],r["names"]) for r in singles})==854
    totals=[]
    for cap in o.cells:
        for name in [*o.names,"all"]:
            for role in ("general","witness","both"):
                selected=[r for r in singles if r["cells"]==cap and name in ("all",r["run"])
                          and role in ("both",r["view"])]
                totals.append(score(selected,run=name,role=role,cells=cap))
    kinds=sorted({r["source"] for r in singles})
    write(o.out/"source.tsv",[score([r for r in singles if r["cells"]==cap and r["source"]==kind],
                                   source=kind,cells=cap) for cap in o.cells for kind in kinds])
    write(o.out/"trials.tsv",rows)
    write(o.out/"offers.tsv",totals)
    write(o.out/"paired.tsv",[r for r in rows if r["label"]!="single"])
    if len(o.cells)==2:
        index={(r["cells"],r["run"],r["view"],r["names"]):r for r in singles}
        shifts=[]
        for role in ("general","witness","both"):
            c=Counter()
            for (k,n,v,r),a in index.items():
                if k==1_000_000 and role in ("both",v):
                    b=index[5_000_000,n,v,r]
                    for key in ("passes","used","used_and_passes","improvements","regressions"):
                        c[key,bool(a[key]),bool(b[key])]+=1
            for key in ("passes","used","used_and_passes","improvements","regressions"):
                shifts.append(dict(role=role,condition=key,neither=c[key,False,False],low=c[key,True,False],
                                   high=c[key,False,True],both=c[key,True,True]))
        write(o.out/"shifts.tsv",shifts)


if __name__=="__main__":
    p=ArgumentParser(description=__doc__)
    for k in ("kernel","raw","out"):
        p.add_argument(k,type=Path)
    p.add_argument("--reference",type=Path)
    p.add_argument("--cells",type=int,nargs="+",choices=CONFIG["BUDGETS"],default=CONFIG["BUDGETS"])
    p.add_argument("--names",nargs="+",choices=CONFIG["NAMES"],default=CONFIG["NAMES"])
    summarize(p.parse_args())
