"""Serve the saved h02 dictionaries through the ordinary X5 scorer."""
from argparse import ArgumentParser
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import runpy

HERE=Path(__file__).resolve().parent
P=runpy.run_path(str(HERE/"scope-fit.py"))
D=runpy.run_path(str(HERE/"scope-data.py"))
FIELDS=("task","verdict","status","winner","search","verification","judge","program")


def serve(o,k):
    state,identity=P["origin"](o,k)
    dest=o.scores/k
    dest.mkdir(parents=True)
    P["checked_program"](["gates/x5-score.lisp",state,identity,str(dest)+"/","full","-",
                          "1","1","5000000","0","0","1","0","1","1"],o.kernel,dest/"run.log")
    print("Checked",k,flush=True)


def audit(o,k):
    ref=D["rows"](o.scores/k/"tasks.tsv")
    off=[D["rows"](r/k/"off/tasks.tsv") for r in o.compare]
    arm="full" if k[0] in "of" else "open-calls"
    old=D["rows"](o.earlier/k/"score"/o.checkpoint/arm/"tasks.tsv")
    assert len(ref)==len(old)==256
    counts=dict(run=k,rows=len(ref),changed=0,programs=0,cost=0,outcomes=0,gained=0,lost=0,
                added_error=0,fewer_error=0,saved=0)
    def bill(r):
        return int(r["search"])+int(r["verification"])
    for a,b,*checks in zip(old,ref,*off,strict=True):
        assert a["task"]==b["task"]
        for c in checks:
            diffs=[(f,b[f],c[f]) for f in FIELDS if b[f]!=c[f]]
            assert not diffs,(k,a["task"],diffs)
        counts["changed"]+=any(a[f]!=b[f] for f in FIELDS)
        counts["programs"]+=a["program"]!=b["program"]
        counts["cost"]+=bill(a)!=bill(b)
        x,y=a["verdict"],b["verdict"]
        counts["outcomes"]+=x!=y
        counts["gained"]+=x!="checked" and y=="checked"
        counts["lost"]+=x=="checked" and y!="checked"
        counts["added_error"]+=x!="wrong" and y=="wrong"
        counts["fewer_error"]+=x=="wrong" and y!="wrong"
        counts["saved"]+=bill(a)-bill(b)
    return counts


if __name__=="__main__":
    cli=ArgumentParser(description=__doc__)
    for arg in ("scores","earlier","table"):
        cli.add_argument(arg,type=lambda s:Path(s).resolve())
    cli.add_argument("--kernel",type=lambda s:Path(s).resolve())
    cli.add_argument("--releases",type=lambda s:Path(s).resolve())
    cli.add_argument("--compare",type=Path,required=True,nargs="+")
    cli.add_argument("--checkpoint",default="h02")
    cli.add_argument("--jobs",type=int,default=2)
    o=cli.parse_args()
    if o.kernel:
        assert o.releases
        with ThreadPoolExecutor(max_workers=o.jobs) as pool:
            list(pool.map(lambda k:serve(o,k),P["NAMES"]))
    D["write"](o.table,[audit(o,k) for k in P["NAMES"]])
