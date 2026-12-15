"""All 3 x 5 interventions draw on the same independent sequence of teacher rows."""
from argparse import ArgumentParser
from pathlib import Path
import runpy

D = Path(__file__).resolve().parent
driver = runpy.run_path(str(D / "lift-run.py"))
PANELS, read = driver["PANELS"], driver["read"]
ARMS = "cold full branch".split()
MODES = "single sequential counterexample batch first".split()
METHODS = [a+"-"+b for a in ARMS for b in MODES]


def collect(a, *, history=False):
    rows = {}
    for panel, (_, n, suites) in PANELS.items():
        for k in range(a.shards):
            for r in read(a.output / f"{panel}-{k}.tsv"):
                sig = panel, r["suite"], int(r["id"])
                m = r["method"]
                assert 1<=sig[2]<=n and sig[1] in suites and (sig[2]-1)%a.shards==k
                assert (sig,m) not in rows and m in a.methods
                source, mode = m.split("-")
                assert r["status"]!="unverified" and r["verdict"]!="unverified"
                if not history:
                    assert r["verdict"]!="inconsistent"
                assert 0 <= int(r["oracle"]) <= int(r["paid"]) <= a.budget
                assert 0 <= int(r["labels"]) <= 7 and 1<=int(r["rounds"])<=8
                if mode in ("first","single"):
                    assert int(r["labels"]) == (7 if mode=="first" else 0) and int(r["rounds"])==1
                if source=="cold":
                    assert int(r["callback"])==0
                if r["verdict"] in ("sound","impostor"):
                    assert r["status"]=="solved" and r["program"]!="none"
                    assert (r["verdict"]=="sound") == (int(r["near"])==int(r["far"])==96)
                else:
                    assert r["program"]=="none" and r["judge"]=="0"
                rows[sig,m]=r
    assert len(rows)==sum(n*len(s) for _,n,s in PANELS.values())*len(a.methods)
    return rows


if __name__=="__main__":
    p=ArgumentParser(description=__doc__)
    p.add_argument("output", type=Path)
    for key in ("tree","samples","library"):
        p.add_argument("--"+key,type=lambda x:Path(x).resolve())
    p.add_argument("--jobs",type=int,default=4)
    p.add_argument("--shards",type=int,default=2)
    p.add_argument("--budget",type=int,default=5_000_000)
    p.add_argument("--historical",action="store_true",help="Keep contradictory-input reports from traceReview for diagnosis")
    a=p.parse_args()
    a.methods, a.script=METHODS,"lift-questions.lisp"
    if a.tree:
        assert a.samples and a.library
        driver["run"](a)
    collect(a,history=a.historical)
