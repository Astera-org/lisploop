"""Compare eager proofs on the same deployments as lift-current.py."""
from argparse import ArgumentParser
from concurrent.futures import ThreadPoolExecutor
from itertools import product
from pathlib import Path
import runpy

HERE=Path(__file__).resolve().parent
R=runpy.run_path(str(HERE/"required-run.py"))
X=R["X"]
read=R["R"]["read"]


def serve(o,key):
    k,mode=key
    state,identity=X["origin"](o,k)
    dest=o.raw/k/mode
    dest.mkdir(parents=True)
    X["checked_program"]([HERE/"required-held.lisp",state,identity,str(dest)+"/","5000000",mode],
                          o.kernel,dest/"run.log")
    now=read(dest/"table.tsv")
    assert len(now)==256
    if mode=="base":
        old=read(o.current/k/"tasks.tsv")
        for a,b in zip(now,old,strict=True):
            for f,g in (("id","task"),("verify","verification"),("search","search"),
                        ("program","program"),("winner","winner"),("status","status"),
                        ("judge","judge"),("verdict","verdict")):
                assert a[f]==b[g],(key,a["id"],f,a[f],b[g])
    proofs=read(dest/"proof.tsv")
    if o.reference:
        ref=o.reference/k/mode
        assert proofs==read(ref/"proof.tsv")
        for a,b in zip(now,read(ref/"table.tsv"),strict=True):
            del a["cpu"],b["cpu"]
            assert a==b,(key,a,b)
    print(*key,sum(x["verdict"]=="checked" for x in now),sum(x["verdict"]=="wrong" for x in now),
          sum(int(x["paid"]) for x in now),sum(int(x["conflict"]) for x in proofs),
          sum(int(x["entered"]) for x in proofs),flush=True)


if __name__=="__main__":
    cli=ArgumentParser(description=__doc__)
    for arg in ("kernel","releases","current","raw"):
        cli.add_argument(arg,type=lambda s:Path(s).resolve())
    cli.add_argument("--checkpoint",default="h02")
    cli.add_argument("--methods",nargs="+",choices=(*R["METHODS"],"dependent"),default=R["METHODS"])
    cli.add_argument("--reference",type=Path)
    cli.add_argument("--jobs",type=int,default=2)
    o=cli.parse_args()
    with ThreadPoolExecutor(max_workers=o.jobs) as pool:
        list(pool.map(lambda key:serve(o,key),product(X["NAMES"],o.methods)))
