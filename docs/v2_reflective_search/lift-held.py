"""Counterfactual service with only the names in a frozen general dictionary."""
from argparse import ArgumentParser
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import runpy

HERE=Path(__file__).resolve().parent
X=runpy.run_path(str(HERE/"scope-fit.py"))
D=runpy.run_path(str(HERE/"scope-data.py"))
NAMES=X["NAMES"]
rows,write=D["rows"],D["write"]


def run(o,key):
    k,mode=key
    src=o.states/k
    dest=o.raw/k/mode
    dest.mkdir(parents=True)
    file=o.time+".sexp"
    runpy.run_path(str(o.kernel/"gates/x5.py"))["verify_checkpoint"](src/file)
    X["checked_program"]([HERE/"lift-held.lisp",str(src)+"/",file,str(dest)+"/",mode],
                         o.kernel,dest/"checks.log")
    print("Scored",k,mode,flush=True)


def compare(o):
    lines=[]
    for k in NAMES:
        base=o.raw/k
        terms=(base/"on/allowed.sexp").read_text()
        assert terms==(base/"off/allowed.sexp").read_text()
        a,b=[rows(base/name/"tasks.tsv") for name in ("off","on")]
        assert len(a)==len(b)==256
        earlier=None
        if o.states:
            ref="full" if k[0] in "of" else "open-calls"
            earlier=rows(o.states/k/"score"/o.time/ref/"tasks.tsv")
            assert len(earlier)==len(a)
        def bill(item):
            return int(item["search"])+int(item["verification"])
        def count(xs,value):
            return sum(x["verdict"]==value for x in xs)
        info=dict(run=k,terms=len(terms.splitlines()),opened=0,offers=0,won=0,
                  before=count(a,"checked"),after=count(b,"checked"),
                  old=count(a,"wrong"),wrong=count(b,"wrong"),
                  gains=0,losses=0,saved=0,common=0,billed=0)
        diverged=0
        for i,(r,s) in enumerate(zip(a,b,strict=True)):
            if earlier:
                prior=earlier[i]
                assert prior["task"]==r["task"]
                diverged+=any(prior[f]!=r[f] for f in
                              ("status","winner","program","verdict","search","verification","judge"))
            assert r["task"]==s["task"]
            assert all(x["verdict"] in ("miss","checked","wrong") and
                       int(x["search"])<=5_000_000 for x in (r,s))
            assert r["sides"]==r["opened"]==r["offers"]==r["paid"]=="0"
            if not terms:
                assert r==s
            info["opened"]+=int(s["opened"])
            info["offers"]+=int(s["offers"])
            info["won"]+=s["source"]!="nil" and s["verdict"]=="checked"
            info["billed"]+=int(s["paid"])
            x,y=r["verdict"]=="checked",s["verdict"]=="checked"
            info["gains"]+=y and not x
            info["losses"]+=x and not y
            info["saved"]+=bill(r)-bill(s)
            if x and y:
                info["common"]+=bill(r)-bill(s)
        if earlier:
            print("Earlier solver discrepancies",k,diverged)
        lines.append(info)
    write(o.table,lines)


if __name__=="__main__":
    cli=ArgumentParser(description=__doc__)
    for arg in ("raw","table"):
        cli.add_argument(arg,type=lambda s:Path(s).resolve())
    for arg in ("kernel","states"):
        cli.add_argument("--"+arg,type=lambda s:Path(s).resolve())
    cli.add_argument("--time",default="h02")
    cli.add_argument("--jobs",type=int,default=2)
    o=cli.parse_args()
    if o.kernel:
        assert o.states
        with ThreadPoolExecutor(max_workers=o.jobs) as group:
            keys=[(k,mode) for k in NAMES for mode in ("off","on")]
            list(group.map(lambda e:run(o,e),keys))
    compare(o)
