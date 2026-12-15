"""Stronger and original judgments with paired changes on the same tasks."""
from argparse import ArgumentParser
from pathlib import Path
import runpy

D=Path(__file__).resolve().parent
S=runpy.run_path(str(D/"required-report.py"))
R=S["K"]
groups=R["X"]["NAMES"]


def load(data,stress,panel,arm):
    x5=arm=="joint"
    source=data/"held"/panel if x5 else data/"raw"/panel/arm
    marks=S["rows"](stress/(panel+".tsv"))
    later={(r["setting"],r["id"]):r for r in marks if r["setting"].startswith(arm+"-")}
    sets={}
    for m in S["METHODS"]:
        current=S["load"](source,m,x5)
        for r in current:
            r["panel"]=panel
            r["recipe"]=r["id"].split("-")[-1] if x5 else panel+"/"+r["id"]
            r["pair"]=r["dense"]=False
            if not r["miss"]:
                test=later.pop((arm+"-"+m,r["id"]))
                assert r["checked"]==(test["original"]=="nil")
                r["pair"]=test["paired"]=="nil"
                r["dense"]=test["box"]=="nil"
            r["adverse"]=r["checked"] and not r["pair"]
            r["box_loss"]=r["checked"] and not r["dense"]
            r["survives"]=r["checked"] and r["pair"] and r["dense"]
            r["fails"]=not r["miss"] and not r["survives"]
        sets[m]=current
    assert not later
    return sets


def report(arm,panel,data,totals,pairs,changes=None):
    for m,xs in data.items():
        totals.append(dict(arm=arm,panel=panel,method=m,n=len(xs),
                           **{f:sum(x[f] for x in xs)
                              for f in "checked wrong miss adverse box_loss survives fails paid".split()}))
    for old,new in S["TESTS"]:
        counts=dict(gains=0,lost=0,new_errors=0,gone_errors=0,common=0,saved_common=0,
                    gains_before=0,lost_before=0,gains_kept=0)
        pos,neg=set(),set()
        for a,b in zip(data[old],data[new],strict=True):
            assert (a["panel"],a["id"])==(b["panel"],b["id"])
            if b["survives"] and not a["survives"]:
                counts["gains"]+=1
                pos.add(a["recipe"])
            if a["survives"] and not b["survives"]:
                counts["lost"]+=1
                neg.add(a["recipe"])
            counts["gains_before"]+=b["checked"] and not a["checked"]
            counts["lost_before"]+=a["checked"] and not b["checked"]
            counts["gains_kept"]+=b["survives"] and not a["checked"]
            counts["new_errors"]+=b["fails"] and not a["fails"]
            counts["gone_errors"]+=a["fails"] and not b["fails"]
            if a["survives"] and b["survives"]:
                counts["common"]+=1
                counts["saved_common"]+=a["paid"]-b["paid"]
            if (changes is not None and (a["checked"]!=b["checked"] or a["survives"]!=b["survives"])
                    and a["program"]!=b["program"]):
                item=dict(arm=arm,panel=panel,before=old,after=new,id=a["id"])
                for tag,r in (("old",a),("new",b)):
                    for k in ("verdict","survives","program"):
                        item[tag+"_"+k]=r[k]
                changes.append(item)
        pairs.append(dict(arm=arm,panel=panel,before=old,after=new,n=len(data[old]),**counts,
                          recipes_gained=len(pos),recipes_lost=len(neg)))


def main(o):
    totals,pairs,changes=[],[],[]
    for arm in ("joint",*R["ARMS"]):
        parts={}
        for p in (groups if arm=="joint" else ("first","second","third")):
            parts[p]=load(o.data,o.stress,p,arm)
            report(arm,p,parts[p],totals,pairs,changes)
        report(arm,"all",S["combine"](parts.values()),totals,pairs)
        if arm!="joint":
            report(arm,"repeat",S["combine"]([parts["first"],parts["second"]]),totals,pairs)
        else:
            for tag in ("transfer","shift"):
                report(arm,tag,S["combine"](parts.values(),lambda r:r["id"].startswith(tag+"-")),totals,pairs)
    o.tables.mkdir(parents=True)
    for label,results in (("arms",totals),("pairs",pairs),("changes",changes)):
        S["write"](o.tables/(label+".tsv"),results)


if __name__=="__main__":
    cli=ArgumentParser(description=__doc__)
    for arg in ("stress","tables"):
        cli.add_argument(arg,type=Path)
    cli.add_argument("--data",type=Path,default=D/"results/required")
    main(cli.parse_args())
