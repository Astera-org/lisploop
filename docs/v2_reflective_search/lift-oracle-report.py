"""Oracle experiment totals, paired changes and application costs. No labels reach training."""
from argparse import ArgumentParser
from collections import defaultdict
from pathlib import Path
import runpy

D = Path(__file__).resolve().parent
q = runpy.run_path(str(D / "lift-oracle-run.py"))
ARMS, MODES = q["ARMS"], q["MODES"]
read, write = (q["driver"][x] for x in ("read","write"))


def earlier(root):
    old = {}
    for sub, arms in [("fresh", {"select-cold":"cold", "select-full":"full"}),
                      ("review-fresh", {"branch-select-full":"branch"})]:
        for file in sorted((root/sub).glob("*-[01].tsv")):
            for r in read(file):
                if r["method"] in arms:
                    k = (file.stem.split("-")[0],r["suite"],int(r["id"]))
                    old[k,arms[r["method"]]+"-off"] = r
    return old


def good(r):
    return r["verdict"]=="sound"


def bad(r):
    return r["verdict"]=="impostor"


def summarize(a):
    old = earlier(a.archive)
    assert len(old)==1184*3
    data = {**q["collect"](a),**old}
    groups=defaultdict(list)
    for k,arm in sorted(old):
        if arm=="cold-off":
            for label in ("all",k[0],"/".join(k[:2])):
                groups[label].append(k)
    totals, paired, changes = [], [], []
    for group, cases in groups.items():
        for arm in ARMS:
            for mode in ["off",*MODES]:
                m=arm+"-"+mode
                rows=[data[k,m] for k in cases]
                def count(field):
                    return sum(int(y.get(field,0)) for y in rows)
                totals.append(dict(group=group,method=m,n=len(rows),correct=sum(map(good,rows)),
                    wrong=sum(map(bad,rows)),vetoed=sum(y["verdict"]=="refuted" for y in rows),
                    budget=sum(y["verdict"]=="budget" for y in rows),
                    unresolved=sum(y["verdict"]=="unsolved" for y in rows),
                    paid=count("paid"),oracle=count("oracle"),labels=count("labels"),rounds=count("rounds"),
                    added=sum(int(y.get("labels",0))>0 for y in rows),judge=count("judge"),
                    callback=count("callback" if mode!="off" else "c-paid"),demands=count("demands")))
                controls = []
                if mode!="off":
                    controls += [arm+"-off", arm+"-single"]
                if mode in ("batch","counterexample"):
                    controls += [arm+"-sequential",arm+"-first"]
                if mode=="batch":
                    controls.append(arm+"-counterexample")
                if arm!="cold":
                    controls.append("cold-"+mode)
                if arm=="branch":
                    controls.append("full-"+mode)
                for base in controls:
                    if base==m:
                        continue
                    pairs=[(data[k,base], data[k,m]) for k in cases]
                    common=[(x,y) for x,y in pairs if good(x) and good(y)]
                    def saving(part):
                        return sum(int(x["paid"])-int(y["paid"]) for x,y in part)
                    paired.append(dict(group=group,method=m,base=base,n=len(pairs),
                        gained=sum(good(y) and not good(x) for x,y in pairs),
                        lost=sum(good(x) and not good(y) for x,y in pairs),
                        introduced=sum(bad(y) and not bad(x) for x,y in pairs),
                        removed=sum(bad(x) and not bad(y) for x,y in pairs),
                        saved=saving(pairs),common=len(common),common_saved=saving(common)))
                    if group=="all" and mode=="counterexample":
                        for (panel,suite,i), (x,y) in zip(cases,pairs,strict=True):
                            if good(x)!=good(y) or bad(x)!=bad(y):
                                changes.append(dict(panel=panel,suite=suite,i=i,method=m,base=base,
                                       before=x["verdict"],after=y["verdict"],labels=y["labels"],
                                       prior=x["program"],returned=y["program"]))
    for name,rows in (("totals",totals),("contrasts",paired),("changes",changes)):
        write(a.output/(name+".tsv"),rows)


if __name__=="__main__":
    cli=ArgumentParser(description=__doc__)
    cli.add_argument("output",type=Path)
    cli.add_argument("--archive",type=Path,default=D/"results/requirements/bindings")
    cli.add_argument("--shards",type=int,default=2)
    cli.add_argument("--budget",type=int,default=5_000_000)
    args=cli.parse_args()
    args.methods=q["METHODS"]
    summarize(args)
