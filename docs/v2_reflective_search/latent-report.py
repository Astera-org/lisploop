"""Paired comparisons for hidden functions. See protocol.md."""
from argparse import ArgumentParser
from collections import Counter
import csv
import json
from pathlib import Path
import re
import runpy

PATH=Path(__file__).resolve().parent
X=runpy.run_path(str(PATH/"latent.py"))
ARMS=X["POLICIES"]
read,digest=X["read"],X["digest"]
BILLS=("paid","search","verify","judge","plans","opened","sides","started","tested","closed",
       "callback","context","held","offered","cutoff","unsupported","interrupted","excluded")
SERIES={"pilot":1811,"first":1847,"second":1891}
EXTRA=[("short","sample"),("short","uniform"),("short","long"),("short","name"),
       ("name","namesample"),("calls","library"),("library","cold"),("passive","calls")]


def write(path,table):
    with path.open("x") as f:
        writer=csv.DictWriter(f,list(table[0]),delimiter="\t",lineterminator="\n")
        writer.writeheader()
        writer.writerows(table)


def check(base,series):
    data=base/"data"
    tasks=json.loads((data/"recipes.json").read_text())
    arms={}
    loaded=set()
    draws={}
    for arm in ARMS:
        site=base/"raw"/arm
        manifest=json.loads((site/"manifest.json").read_text())
        cfg=manifest["settings"]
        loaded.add(cfg["pin"])
        assert (cfg["arm"],cfg["budget"],cfg["draw"])==(arm,10_000_000,SERIES[series])
        assert cfg["client"]==digest(PATH/"latent.lisp")
        assert cfg["data"]=={k:digest(data/k) for k in X["DATA"]}
        assert manifest["results"]=={k:digest(site/k) for k in X["RESULTS"]}
        proposals=(site/"contexts.sexp").read_text().splitlines()
        draws[arm]=proposals
        rows=read(site/"table.tsv")
        assert len(rows)==len(tasks)
        for i,r in enumerate(rows):
            for k in BILLS+("rival",):
                r[k]=int(r[k])
            r["series"]=series
            assert tasks[i]["id"]==int(r["id"])==i
            status=r["verdict"]
            assert status in ("checked","miss","wrong") and r["status"]!="unverified"
            assert (status=="miss")== (r["status"]!="solved")
            assert r["search"]<=cfg["budget"] and r["verify"]>=0
            assert r["paid"]==r["search"]+r["verify"] and r["judge"]>=0
            assert 0<=r["started"]<=r["sides"]<=r["plans"] and r["offered"]<=r["held"]
            if r["source"]!="nil":
                assert r["source"] in proposals and r["offered"]>0
            if r["names"]:
                assert arm in ("name","namesample")
            if arm in ("library","cold"):
                assert r["plans"]==r["callback"]==0
            if arm in ("library","cold","calls","passive","name","namesample"):
                assert r["started"]==r["sides"]==r["context"]==0
        arms[arm]=rows
    assert len(loaded)==1
    assert draws["name"]==draws["short"] and draws["sample"]==draws["namesample"]
    assert len(draws["name"])==len(draws["sample"])==len(draws["uniform"])
    for arm in ("calls","passive","long","short","both","sample","uniform"):
        assert digest(base/"raw"/arm/"entries.sexp")==digest(base/"raw/library/entries.sexp")
    return tasks,arms,loaded.pop()


def setup(base,series):
    lines=[]
    for arm in ARMS:
        path=base/"raw"/arm
        log=(path/"learn.log").read_text()
        if arm!="cold":
            assert "X6 passed" in log
        def value(pattern):
            hit=re.search(pattern,log)
            if hit:
                return int(hit[1])
            return 0
        draws=list(re.findall(r"Draw choices \d+ pool \d+ target (\d+) size (\d+) law (\d+)",log))
        if arm in ("sample","namesample","uniform"):
            assert len(draws)==len((path/"contexts.sexp").read_text().splitlines())
        def ledger(prefix):
            return value(prefix+r" #S\(ledger :total (\d+)")
        lines.append(dict(series=series,arm=arm,acquisition=ledger("Acquisition"),probe=ledger("Checking"),
                          pricing=value(r"(\d+) pricing and inference cells"),
                          unary=ledger("Algebra"),mixed=ledger("Mixed total"),
                          bits=value(r"Experimental definitions \d+ bits (\d+)"),
                          selection=value(r"Selection (\d+) diagnostics"),
                          diagnostic=value(r"Selection \d+ diagnostics (\d+)"),
                          drawn=len(draws),match=sum(int(d) for a,b,d in draws),
                          distance=sum(abs(int(a)-int(b)) for a,b,d in draws)))
    return lines


def main(src,dest,series):
    dest.mkdir(parents=True)
    setups,allrows,tests,changes=[],[],[],[]
    experiments={}
    seen=set()
    pins=set()
    for key in series:
        base=src/key
        tasks,arms,pin=check(base,key)
        pins.add(pin)
        setups.extend(setup(base,key))
        for t in tasks:
            assert t["fingerprint"] not in seen
            seen.add(t["fingerprint"])
        experiments[key]=(tasks,arms)
    assert len(pins)==1
    if {"first","second"}.issubset(experiments):
        def join(f):
            return f(experiments["first"])+f(experiments["second"])
        experiments["repeat"]=(join(lambda x:x[0]),{a:join(lambda x:x[1][a]) for a in ARMS})
    for key,(tasks,arms) in experiments.items():
        groups={"all":list(range(len(tasks)))}
        for k,t in enumerate(tasks):
            for tag in (t["family"],"cost"+str(t["cost"]),"postscan" if t["postscan"] else "else"):
                groups.setdefault(tag,[]).append(k)
        for tag,ids in groups.items():
            def panel(arm):
                return [arms[arm][j] for j in ids]
            for arm in ARMS:
                items=panel(arm)
                totals=Counter(r["verdict"] for r in items)
                good=[r for r in items if r["verdict"]=="checked"]
                allrows.append(dict(series=key,group=tag,arm=arm,n=len(items),checked=totals["checked"],
                                    wrong=totals["wrong"],miss=totals["miss"],rival=sum(r["rival"] for r in items),
                                    direct=sum(r["source"]!="nil" for r in good),named=sum(bool(r["names"]) for r in good),
                                    **{k:sum(r[k] for r in items) for k in BILLS}))
            comparisons=[(k,b) for b in ("passive","library") for k in ARMS if k!=b]
            for arm,ref in dict.fromkeys(comparisons+EXTRA):
                m=dict(series=key,group=tag,arm=arm,ref=ref,n=len(ids),checked=0,wrong=0,
                       gain=0,loss=0,added=0,removed=0,saved=0,common=0,shared=0,earlier=0,later=0)
                for i,x,y in zip(ids,panel(ref),panel(arm),strict=True):
                    v,w=x["verdict"],y["verdict"]
                    m["gain"]+=v!="checked" and w=="checked"
                    m["loss"]+=v=="checked" and w!="checked"
                    m["added"]+=v!="wrong" and w=="wrong"
                    m["removed"]+=v=="wrong" and w!="wrong"
                    m["saved"]+=x["paid"]-y["paid"]
                    if v==w=="checked":
                        m["common"]+=1
                        m["shared"]+=x["paid"]-y["paid"]
                        m["earlier"]+=x["paid"]
                        m["later"]+=y["paid"]
                    if key!="repeat" and tag=="all" and (v!=w or x["program"]!=y["program"]):
                        t=tasks[i]
                        changes.append(dict(series=key,id=t["id"],arm=arm,ref=ref,old=v,new=w,
                                            before=x["paid"],paid=y["paid"],family=t["family"],cost=t["cost"],
                                            postscan=int(t["postscan"]),winner=y["winner"],recipe=t["tree"],
                                            p=t["p"],q=t["q"],origin=y["source"],named=y["names"],
                                            first=x["program"],last=y["program"]))
                m["checked"]=m["gain"]-m["loss"]
                m["wrong"]=m["added"]-m["removed"]
                tests.append(m)
    for name,table in (("setup",setups),("arms",allrows),("contrasts",tests),("changes",changes)):
        write(dest/(name+".tsv"),table)


if __name__=="__main__":
    cli=ArgumentParser(description=__doc__)
    cli.add_argument("results",type=Path)
    cli.add_argument("dest",type=Path)
    cli.add_argument("--series",nargs="+",default=list(SERIES),choices=list(SERIES))
    opts=cli.parse_args()
    main(opts.results,opts.dest,opts.series)
