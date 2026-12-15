"""Verify identical search controls and isolate withdrawing an accepted answer."""
from collections import defaultdict
from itertools import combinations
from pathlib import Path
import argparse
import runpy

R = runpy.run_path(str(Path(__file__).with_name("row-report.py")))
MODES = ("base","spent","review")
NUM = "work paid judge errors rival_errors opened tested hit reviewed cost different stopped".split()


def read(source,base=None,modes=MODES):
    matched = dict(R["decisions"](base,["plain"])) if base else None
    results = defaultdict(dict)
    for suite,parts in R["FAMILIES"].items():
        for row in R["read"](source/(suite+".tsv")):
            key = row["suite"],int(row["id"])
            assert key[0] in parts and 1<=key[1]<=R["COUNTS"][key[0]]
            methods = results[key]
            m = row["method"]
            assert m in MODES and m not in methods
            methods[m]=row
            for name in NUM:
                row[name]=int(row[name])
                assert row[name]>=0
            assert row["work"]<=row["paid"] and row["work"]<=5000000
            assert row["status"]!="unverified"
            assert row["verdict"]==("miss" if row["status"]!="solved" else "wrong" if row["errors"] else "checked")
            if row["rival"]!="nil":
                assert row["status"]!="solved"
            else:
                assert row["rival_errors"]==0
            if m=="base" and matched is not None:
                prior=matched[key]["plain"]
                assert row["different"]==0 and row["paid"]==prior["total"]
                for col in ("work","verdict","program","status","winner","opened","tested"):
                    assert prior[col]==row[col],(key,col,prior[col],row[col])
    assert len(results)==sum(R["COUNTS"].values())
    if matched is not None:
        assert matched.keys()==results.keys()
    for key,forms in sorted(results.items()):
        assert set(forms)==set(modes)
        if "review" not in modes:
            yield key, forms
            continue
        a,b = forms["spent"],forms["review"]
        for c in ("work","program","errors","tested","different","stopped","cost","winner"):
            assert a[c]==b[c],(key,c,a[c],b[c])
        yield key,forms


def report(o):
    totals=defaultdict(list)
    for name,prior in (("fixed",o.ordinary),("increasing",o.study/"dev")):
        groups=defaultdict(list)
        for (part,i),modes in read(o.study/name,prior):
            for scope in (part,"all"):
                groups[scope].append(modes)
            for a,b in combinations(MODES,2):
                x,y=modes[a],modes[b]
                if any(x[c]!=y[c] for c in ("verdict","status","program","rival")):
                    totals["changes"].append(dict(order=name,suite=part,id=i,before=a,after=b,
                        was=x["verdict"],now=y["verdict"],old_status=x["status"],status=y["status"],
                        before_work=x["work"],work=y["work"],prior=x["program"],program=y["program"],
                        rival=y["rival"],errors=y["errors"],other=y["rival_errors"],
                        extra=y["different"],stopped=y["stopped"]))
        for scope,items in groups.items():
            group=dict(order=name,suite=scope,n=len(items))
            for mode in MODES:
                rows=[r[mode] for r in items]
                totals["summary"].append(dict(group,mode=mode,
                    checked=sum(r["verdict"]=="checked" for r in rows),
                    wrong=sum(r["verdict"]=="wrong" for r in rows),
                    rival=sum(r["rival"]!="nil" for r in rows),
                    rival_better=sum(r["rival"]!="nil" and r["rival_errors"]<r["errors"] for r in rows),
                    more=sum(r["different"]>0 for r in rows),
                    stopped_tasks=sum(r["stopped"]>0 for r in rows),
                    **{k:sum(r[k] for r in rows) for k in NUM}))
            for a,b in combinations(MODES,2):
                pairs=[(r[a],r[b]) for r in items]
                shared=[(x,y) for x,y in pairs if x["verdict"]==y["verdict"]=="checked"]
                moved={k+"_"+v:sum(x["verdict"]!=v==y["verdict"] for x,y in sides)
                       for k,sides in (("added",pairs),("lost",[(y,x) for x,y in pairs]))
                       for v in ("checked","wrong")}
                totals["paired"].append(dict(group,before=a,after=b,**moved,
                    changes=sum(x["program"]!=y["program"] for x,y in pairs),
                    extra_rivals=sum(x["rival"]=="nil" and y["rival"]!="nil" for x,y in pairs),
                    lost_rivals=sum(x["rival"]!="nil" and y["rival"]=="nil" for x,y in pairs),
                    more_work=sum(y["work"]-x["work"] for x,y in pairs),
                    more_paid=sum(y["paid"]-x["paid"] for x,y in pairs),
                    common=len(shared),common_extra=sum(y["work"]-x["work"] for x,y in shared)))
    o.out.mkdir(parents=True,exist_ok=True)
    for key,rows in totals.items():
        R["save"](o.out/(key+".tsv"),rows)


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    for k in ("study","ordinary","out"):
        p.add_argument(k,type=Path)
    report(p.parse_args())
