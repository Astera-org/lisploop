"""Run the positive trace ablation on either direct functions or the service panels."""
import argparse
from pathlib import Path
import runpy

D=Path(__file__).resolve().parent
d=runpy.run_path(str(D/"direct.py"))
g=d["data"]
arms="guarded root direct review rivals extended".split()


def verify(out,previous):
    # The new meter fields must be zero on every control visit.
    for f in sorted(out.rglob("*.tsv")):
        if f.parent.name not in {"trials","public"} and f.name not in {"branches.tsv","counts.tsv"}:
            continue
        def controls(file):
            return [r for r in g["read"](file) if r["method"] in arms[:3]]
        for a,b in zip(controls(previous/f.relative_to(out)),controls(f),strict=True):
            assert a=={key:b[key] for key in a},(a,b)
            assert all(b[key]=="0" for key in b.keys()-a.keys()),b


def report(out,direct,tree,jobs,previous):
    if direct:
        if tree:
            d["replay"](tree,out,jobs,arms)
        d["report"](out,arms)
    else:
        if tree:
            g["rerun"](tree,out,jobs,arms,arms,arms)
        g["study"](out,arms,arms)
        g["comparisons"](out,arms)
        g["challenges"](out,arms)
    verify(out,previous)


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("folder",type=Path)
    p.add_argument("--tree",type=Path)
    p.add_argument("--jobs",type=int,default=4)
    p.add_argument("--direct",action="store_true")
    p.add_argument("--previous",type=Path)
    o=p.parse_args()
    report(o.folder.resolve(),o.direct,o.tree and o.tree.resolve(),o.jobs,
           o.previous or g["T"]/("direct" if o.direct else "origin"))
