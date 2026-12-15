"""Replay controls and measure comparing successful traces, including interruption."""
from argparse import ArgumentParser
from pathlib import Path
import runpy

D = Path(__file__).resolve().parent
lift = runpy.run_path(str(D / "lift-report.py"))
contrast = lift["contrast"]
collect, write = (lift["driver"][x] for x in ("collect", "write"))
BASE = ["full", "select-full"]
MODES = [p + b for b in BASE for p in ("", "branch-", "complete-")]


def report(a):
    data = collect(a)
    a.output = a.baseline
    a.methods = lift["driver"]["METHODS"]
    old = collect(a)
    keys = sorted(k for k, m in old if m==BASE[0])
    for k in keys:
        for m in BASE:
            r = old[k,m]
            assert all(data[k,m][f]==v for f,v in r.items()), (k, m)
    groups = {"all": keys}
    for k in keys:
        groups.setdefault(k[0], []).append(k)
        groups.setdefault("/".join(k[:2]), []).append(k)
    changes, totals = [], []
    for base in BASE:
        for first in ("branch-", "complete-"):
            method = first + base
            for group, cases in groups.items():
                pairs = [(data[k,base], data[k,method]) for k in cases]
                row = contrast(group,method,base,pairs)
                for label in ("separate", "extra", "interrupted"):
                    counts = [int(y["c-"+label]) for x,y in pairs]
                    row[label] = sum(counts)
                    row[label+"_tasks"] = sum(c>0 for c in counts)
                for x,y in pairs:
                    assert int(y["c-separate"]) <= int(y["c-paid"])
                totals.append(row)
                if group != "all":
                    continue
                for (panel,suite,i), (x,y) in zip(cases,pairs,strict=True):
                    if x["verdict"]!=y["verdict"]:
                        changes.append(dict(panel=panel,suite=suite,i=i,method=method,base=base,
                                            before=x["verdict"],after=y["verdict"],
                                            route=x["winner"],winner=y["winner"],extra=y["c-extra"],
                                            interrupted=y["c-interrupted"],first=x["program"],program=y["program"]))
    assert a.baseline!=a.review
    write(a.review/"summary.tsv", totals)
    write(a.review/"differences.tsv", changes)


if __name__=="__main__":
    cli=ArgumentParser(description=__doc__)
    cli.add_argument("review",type=Path)
    cli.add_argument("baseline",type=Path)
    cli.add_argument("--budget",type=int,default=5_000_000)
    cli.add_argument("--shards",type=int,default=2)
    args=cli.parse_args()
    args.methods, args.output = MODES, args.review
    report(args)
