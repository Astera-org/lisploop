"""Taskwise effects of required observations. See protocol.md."""
from argparse import ArgumentParser
from collections import Counter,defaultdict
from pathlib import Path
import runpy

HERE=Path(__file__).resolve().parent
K=runpy.run_path(str(HERE/"required-run.py"))
D=runpy.run_path(str(HERE/"scope-data.py"))
rows,write=D["rows"],D["write"]
TESTS=(("base","reject"),("base","first"),("base","all"),("reject","first"),
       ("reject","all"),("first","all"))
WORK="search verify paid judge plans opened tested closed callback held cutoff unsupported interrupted excluded".split()
PROOFS="complete conflict limited definition depth fault fuel scope answers entered inference".split()
EXTRA="sides started context offered rival".split()
METHODS=K["METHODS"]


def load(folder,method,x5):
    tally=rows(folder/method/"proof.tsv")
    data=rows(folder/method/"table.tsv")
    assert len(data)==(256 if x5 else 96)
    seen=set()
    for i,(r,stats) in enumerate(zip(data,tally,strict=True)):
        assert r["id"]==stats.pop("id") and r["id"] not in seen
        seen.add(r["id"])
        if x5:
            assert r["id"]==("transfer" if i<128 else "shift")+f"-{i%128:05d}"
        else:
            assert str(i)==r["id"]
        stats["inference"]=stats.pop("paid")
        assert set(stats)==set(PROOFS)
        r.update(stats)
        for f in WORK+PROOFS+EXTRA:
            r[f]=int(r.get(f,0))
            assert r[f]>=0
        assert r["verdict"] in ("miss","wrong","checked")
        assert (r["status"]=="solved")==(r["verdict"]!="miss")
        assert r["status"] in ("solved","underdetermined","unsolved","solved-with-residual")
        assert r["program"]!="nil" or r["verdict"]=="miss"
        r["abstained"]=r["status"]=="underdetermined"
        assert r["paid"]==r["search"]+r["verify"]
        assert r["inference"]<=r["callback"]<=r["search"]<=(5_000_000 if x5 else 10_000_000)
        assert r["entered"]<=r["answers"]
        if method=="base":
            assert not any(r[f] for f in PROOFS)
        if method in ("base","reject"):
            assert not r["entered"]
        if method=="first":
            assert r["entered"]<=r["complete"]
        assert r["paid"]>=r["callback"]
        r["other"]=r["search"]-r["callback"]
        r["checked"]=r["verdict"]=="checked"
        r["wrong"]=r["verdict"]=="wrong"
        r["miss"]=r["verdict"]=="miss"
        r["root"]=r["checked"] and r["winner"]=="callback"
        r["from_side"]=r["checked"] and r.get("source","nil")!="nil"
        r["rejected"]=r["conflict"]>0
        r["analysed"]=r["inference"]>0
    return data


def record(folder,title,x5):
    sets={m:load(folder,m,x5) for m in METHODS}
    for batch in zip(*sets.values(),strict=True):
        assert len({r["id"] for r in batch})==1
        first=batch[0]
        for r in batch:
            r["source_set"]=title
            r["question"]=("" if x5 else title+"/")+r["id"]
            if not any(b["inference"] for b in batch):
                assert all(v==first[k] for k,v in r.items() if k!="cpu"),(title,r["id"])
    return sets


def report(group,title,sets,totals,pairs,changes=None):
    for method,data in sets.items():
        metrics="checked wrong miss abstained root from_side analysed rejected other".split()+WORK+PROOFS+EXTRA
        totals.append(dict(group=group,panel=title,method=method,n=len(data),
                           **{f:sum(r[f] for r in data) for f in metrics}))
    for old,new in TESTS:
        counts=Counter(dict(gained=0,lost=0,added=0,removed=0,on_conflict=0,root_wins=0,root_loss=0,
                            programs=0,mutual=0,saved=0,common=0,earlier=0,later=0,
                            proof_cost=0,callback=0,other=0,verify=0,judge=0,changed_cost=0))
        distinct=defaultdict(set)
        for a,b in zip(sets[old],sets[new],strict=True):
            assert a["question"]==b["question"]
            gain=b["checked"] and not a["checked"]
            loss=a["checked"] and not b["checked"]
            added=b["wrong"] and not a["wrong"]
            removed=a["wrong"] and not b["wrong"]
            counts.update(gained=gain,lost=loss,added=added,removed=removed,
                          on_conflict=gain and b["rejected"],root_wins=gain and b["root"],
                          root_loss=loss and a["root"],programs=a["program"]!=b["program"],
                          saved=a["paid"]-b["paid"],proof_cost=b["inference"]-a["inference"],
                          changed_cost=a["paid"]!=b["paid"])
            for f in ("callback","other","verify","judge"):
                counts[f]+=a[f]-b[f]
            if a["checked"] and b["checked"]:
                counts.update(mutual=1,common=a["paid"]-b["paid"],earlier=a["paid"],later=b["paid"])
            for label,hit in (("gain",gain),("loss",loss),("added",added),("removed",removed)):
                if hit:
                    distinct[label].add(a["question"])
            if changes is not None and (a["verdict"]!=b["verdict"] or a["program"]!=b["program"]):
                item=dict(group=group,panel=title,before=old,after=new,id=a["id"])
                for tag,r in (("old",a),("new",b)):
                    for k in ("verdict","winner","paid","callback","inference","conflict","entered","program"):
                        item[tag+"_"+k]=r[k]
                changes.append(item)
        assert counts["saved"]==counts["callback"]+counts["other"]+counts["verify"]
        assert counts["common"]==counts["earlier"]-counts["later"]
        pairs.append(dict(group=group,panel=title,before=old,after=new,n=len(sets[old]),**counts,
                          **{"distinct_"+f:len(distinct[f]) for f in ("gain","loss","added","removed")}))


def combine(sources,choose=lambda r:True):
    return {m:[r for s in sources for r in s[m] if choose(r)] for m in METHODS}

def main(o):
    totals,pairs,changes=[],[],[]
    if o.series:
        for arm in K["ARMS"]:
            found={}
            for s in o.series:
                found[s]=record(o.root/"raw"/s/arm,s,False)
                report(arm,s,found[s],totals,pairs,changes)
            if {"first","second"}.issubset(found):
                report(arm,"repeat",combine([found["first"],found["second"]]),totals,pairs)
    if o.releases:
        models={k:record(o.root/"held"/k,k,True) for k in o.releases}
        for k,data in models.items():
            report("x5",k,data,totals,pairs,changes)
        report("x5","all",combine(models.values()),totals,pairs)
        for tag in ("transfer","shift"):
            report("x5",tag,combine(models.values(),lambda r:r["id"].startswith(tag+"-")),totals,pairs)
        for tag in ("31981","36913"):
            sources=[s for k,s in models.items() if k.endswith(tag)]
            if sources:
                report("x5",tag,combine(sources),totals,pairs)
    o.out.mkdir(parents=True)
    for name,items in [("arms",totals),("pairs",pairs),("changes",changes)]:
        if items:
            write(o.out/(name+".tsv"),items)


if __name__=="__main__":
    cli=ArgumentParser(description=__doc__)
    cli.add_argument("root",type=Path)
    cli.add_argument("out",type=Path)
    cli.add_argument("--series",nargs="*",default=["first","second","third"])
    cli.add_argument("--releases",nargs="*",default=K["X"]["NAMES"])
    main(cli.parse_args())
