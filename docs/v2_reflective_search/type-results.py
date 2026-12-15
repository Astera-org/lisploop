"""Compare priced searches to each other and to the unchanged instrumented reference."""
import argparse
from collections import Counter
import csv
from hashlib import sha256
from pathlib import Path
import runpy

D=Path(__file__).resolve().parent
M=runpy.run_path(str(D/"type-prices.py"))
G=M["G"]


def table(path):
    with path.open() as f:
        return list(csv.DictReader(f,delimiter="\t"))


def rows(profile,pairs):
    methods=M["VERSIONS"]
    known={r["run"]:r for r in table(profile/"sources.tsv")}
    checks={(r["run"],r["method"]):r for r in table(pairs/"versions.tsv")}
    assert len(known)==16 and len(checks)==32
    def read(path,digest):
        assert sha256(path.read_bytes()).hexdigest()==digest
        return table(path)
    for key,info in known.items():
        filename=key+".tsv"
        probe=read(profile/"raw"/filename,info["rows"])
        def arm(name):
            ref=checks[key,name]
            assert info["checkpoint"]==ref["source"]
            return read(pairs/name/filename,ref["rows"])
        group="functions" if key[0] in G["FAMILIES"][0][1] else "specialized"
        assert len(probe)==192
        for i,(q,b,a) in enumerate(zip(probe,*map(arm,methods),strict=True)):
            assert all(r["run"]==key and int(r["id"])==i for r in (b,a,q))
            assert all(q[k]==b[k] for k in ("names","status","verdict","search","judge"))
            assert b["names"]==a["names"] and b["outside"]==b["tests"]=="0"
            assert int(a["search"])<=1250000
            view="zero" if not int(q["connected"]) else (
                "partial" if int(q["connected"])<int(q["buildable"]) else "all")
            yield group,view,q,b,a


def describe(group,items):
    c=Counter()
    for q,x,y in items:
        new=lambda kind:int(y[kind])
        old=lambda kind:int(x[kind])
        c.update(tasks=1,checked=x["verdict"]=="checked",after=y["verdict"]=="checked",
                 verdict=x["verdict"]!=y["verdict"],program=x["program"]!=y["program"],
                 changed_rows=x["rows"]!=y["rows"],to_miss=x["status"]=="cutoff" and y["status"]=="miss",
                 to_cutoff=y["status"]=="cutoff" and x["status"]=="miss",
                 cheaper=new("search")<old("search"),dearer=new("search")>old("search"),
                 prior=old("search"),paid=new("search"),saved=old("search")-new("search"),
                 common_saved=(old("search")-new("search"))*(x["verdict"]==y["verdict"]=="checked"),
                 judge_saved=old("judge")-new("judge"),proposed=int(q["cost"])+int(q["edges"]),
                 analysis=new("outside"),lookups=new("tests"),before_class=old("classes"),
                 after_class=new("classes"),before_candidates=old("candidates"),
                 after_candidates=new("candidates"))
    assert c["prior"]-c["paid"]==c["saved"]
    return dict(group=group,**c)


if __name__=="__main__":
    cli=argparse.ArgumentParser(description=__doc__)
    for field in ("profile","pairs","out"):
        cli.add_argument(field,type=Path)
    o=cli.parse_args()
    groups={}
    for family,view,q,b,a in rows(o.profile,o.pairs):
        for item in (q["run"],family,family+"-"+view):
            groups.setdefault(item,[]).append((q,b,a))
    G["save"](o.out,[describe(k,v) for k,v in sorted(groups.items())])

