"""Compare the selection rule across nested scopes."""
import argparse
import runpy
from pathlib import Path

D=Path(__file__).resolve().parent
g=runpy.run_path(str(D/"selection.py"))
arms="guarded source-full root independent direct".split()


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("out",type=Path)
    p.add_argument("--tree",type=Path)
    p.add_argument("--jobs",type=int,default=4)
    o=p.parse_args()
    out=o.out.resolve()
    if o.tree:
        g["rerun"](o.tree.resolve(),out,o.jobs,arms,arms,arms)
    g["study"](out,arms,arms)
    g["comparisons"](out,arms)
    g["challenges"](out,arms)
    # Compare complete receipts including work and failures.
    for now in sorted(out.rglob("*.tsv")):
        if now.stem in ("totals","decisions","service","service-decisions","check"):
            continue
        earlier=g["T"]/"selection"/now.relative_to(out)
        def controls(path):
            return [r for r in g["read"](path) if r["method"] in ("guarded","source-full")]
        assert controls(earlier)==controls(now),now
