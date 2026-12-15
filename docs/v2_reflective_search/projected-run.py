"""Match candidate sets on the two fixed module panels. Training is never resumed."""
import argparse
from pathlib import Path
import runpy
import subprocess
from concurrent.futures import ThreadPoolExecutor

D = Path(__file__).resolve().parent
S = runpy.run_path(str(D / "isolated.py"))
read = runpy.run_path(str(D / "inactive.py"))["load"]


def run(a):
    out = a.out.resolve()
    raw = out/"raw"
    tasks = [(seed,"branch",cap) for cap in S["CAPS"] for seed in S["SEEDS"]]
    if a.solver:
        raw.mkdir(parents=True)
        kernel = a.source.resolve() / "v2"
        train = runpy.run_path(str(kernel/"gates/x5.py"))
        base = kernel/"gates/results"
        ids = {s:S["source"](train,base,s)[0] for s in S["SEEDS"]}
        def work(task):
            seed,mode,cap = task
            cmd = ["sbcl","--dynamic-space-size","8000","--script",D/"projected-service.lisp",
                   base/f"v{seed}/state.sexp",ids[seed],mode,str(cap),
                   raw/f"{seed}-{mode}-{cap}.tsv",raw/f"{seed}-{cap}-metrics.tsv"]
            subprocess.run(cmd,cwd=a.solver.resolve()/"v2",check=True)
        with ThreadPoolExecutor(max_workers=a.jobs) as pool:
            list(pool.map(work,tasks))
    a.output = out
    S["report"](a,tasks)
    rows = []
    for seed,mode,cap in tasks:
        name = f"{seed}-{mode}-{cap}.tsv"
        new = read(raw/name)
        old = read(a.before/"raw"/name)
        counts = read(raw/f"{seed}-{cap}-metrics.tsv")
        for base,row,tr in zip(old,new,counts,strict=True):
            assert all(base[k]==row[k]==tr[k] for k in ("kind","names"))
            num = {k:int(v) for k,v in tr.items() if k not in ("kind","names")}
            assert 0 <= num["disproved"] <= num["opened"] <= num["plans"]
            assert 0 <= num["projection"] <= num["paid"] == int(row["callback"])
            assert int(row["work"])>=num["paid"]
            # Compare with the same candidate set without projections.
            b = S["compare"](old[0],base)
            c = S["compare"](new[0],row)
            if row["kind"]=="base":
                assert all(row[k]==base[k] for k in row if k!="seconds")
            rank = {"checked":1,"wrong":-1,"miss":0}
            # Compare pairwise outcomes independently of the incumbent test.
            delta = [rank[x]-rank[y]
                     for x,y in zip(row["verdicts"].split(","),base["verdicts"].split(","),strict=True)]
            rows.append(dict(seed=seed,cap=cap,kind=row["kind"],names=row["names"],**num,
                             prior=int(b["callback"]),service_saved=b["paid"]-c["paid"],
                             caller_saved=int(b["callback"])-int(c["callback"]),
                             old_good=b["checked"],new_good=c["checked"],old_wrong=b["wrong"],new_wrong=c["wrong"],
                             better=sum(x>0 for x in delta),worse=sum(x<0 for x in delta),
                             pass_before=b["passes"],pass_after=c["passes"],uses_before=b["calls"],uses_after=c["calls"]))
    S["write"](out/"projection.tsv",rows)


if __name__=="__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("before",type=Path)
    p.add_argument("out",type=Path)
    p.add_argument("--source",type=Path)
    p.add_argument("--solver",type=Path)
    p.add_argument("--jobs",type=int,default=1)
    run(p.parse_args())
