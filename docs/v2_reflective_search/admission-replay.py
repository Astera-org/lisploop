"""Return to the moment each proposal was up for admission."""
import argparse
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import runpy
import subprocess

D = Path(__file__).resolve().parent
S = runpy.run_path(str(D / "isolated.py"))
read = runpy.run_path(str(D / "inactive.py"))["load"]
write = S["write"]


def run(o):
    src = o.kernel.resolve() / "v2"
    output = o.out.resolve()
    base = src/"gates/results"
    tool = runpy.run_path(str(src/"gates/x5.py"))
    data = read(o.prior/"trials.tsv")
    rows = defaultdict(set)
    for r in data:
        if r["kind"]=="lifted":
            assert int(r["campaign"])>0
            rows[int(r["seed"]),int(r["campaign"])].add(r["names"])
    output.mkdir(parents=True)
    def replay(seed):
        identity,_ = S["source"](tool,base,seed)
        steps = sorted(k for s,k in rows if s==seed)
        name = output/f"v{seed}.tsv"
        with name.open("x") as f:
            subprocess.run(["sbcl","--dynamic-space-size","9500","--script",D/"admission-state.lisp",
                base/f"v{seed}/state.sexp",identity,str(output)+"/",str(max(steps))],
                cwd=src, stdout=f,check=True)
        events = read(name)
        assert [int(t["step"]) for t in events]==steps
        for r in events:
            assert int(r["seed"])==seed and (output/r["file"]).is_file()
            assert set(r["names"].split(","))==rows[seed,int(r["step"])]
        return events
    with ThreadPoolExecutor(max_workers=o.jobs) as pool:
        ledger = [r for batch in pool.map(replay,S["SEEDS"]) for r in batch]
    assert len(ledger)==len(rows)
    write(output/"index.tsv",ledger)


if __name__=="__main__":
    p = argparse.ArgumentParser(description=__doc__)
    for k in ("kernel","prior","out"):
        p.add_argument(k,type=Path)
    p.add_argument("--jobs",type=int,default=1)
    run(p.parse_args())
