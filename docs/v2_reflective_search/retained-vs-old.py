"""Which of the earlier targeted runs are still exact controls?"""
from collections import Counter
from pathlib import Path
import argparse
import runpy

D = Path(__file__).resolve().parent
r = runpy.run_path(str(D / "retained-report.py"))


def main(opt):
    db,_ = r["collect"](opt.src,2)
    rows = []
    methods = Counter()
    seen = set()
    metrics = ["paid","callback","demands"]
    for p in r["panels"]:
        for j in range(2):
            for x in r["read"](opt.old / f"{p}-{j}.tsv"):
                if not x["method"].endswith("-counterexample"):
                    continue
                sig = p,x["suite"],int(x["id"])
                m = x["method"].replace("counterexample","fresh")
                a = db[sig,m]
                assert (sig,m) not in seen
                seen.add((sig,m))
                methods[m]+=1
                changes = [k for k,v in x.items() if k!="method" and str(a[k])!=v]
                if changes:
                    assert set(changes).issubset(metrics)
                    rows.append(dict(panel=p,suite=sig[1],id=sig[2],method=m,
                                     **{k:a[k]-int(x[k]) for k in metrics}))
    assert len(methods)==3 and all(n==1184 for n in methods.values())
    print(len(seen),"matched runs,",len(rows),"changes to costs")
    r["write"](opt.output,rows)


if __name__=="__main__":
    p = argparse.ArgumentParser(description=__doc__)
    for k in ("src","old","output"):
        p.add_argument(k,type=Path)
    main(p.parse_args())
