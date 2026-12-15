"""Re-run the hidden-function panels with forced observations switched independently."""
from argparse import ArgumentParser
from concurrent.futures import ThreadPoolExecutor
from itertools import product
from pathlib import Path
import runpy

HERE=Path(__file__).resolve().parent
X=runpy.run_path(str(HERE/"scope-fit.py"))
R=runpy.run_path(str(HERE/"latent.py"))
ARMS=("calls","short","both")
METHODS=("base","reject","first","all")


def launch(args,key):
    series,arm,method=key
    base=args.inputs/series
    given=base/"data/given.sexp"
    d=args.raw/series/arm/method
    d.mkdir(parents=True)
    X["checked_program"]([HERE/"required-search.lisp",given,str(d)+"/",arm,str(args.budget),method],
                         args.kernel,d/"search.log")
    X["checked_program"]([HERE/"latent.lisp","judge",given,str(d)+"/",base/"data/judge.sexp"],
                         args.kernel,d/"judge.log")
    check=R["read"](d/"table.tsv")
    if args.reference or (method=="base" and args.budget==10_000_000):
        ref=(args.reference/series/arm/method if args.reference else base/"raw"/arm)
        assert R["digest"](ref/"entries.sexp")==R["digest"](d/"entries.sexp")
        if args.reference:
            assert R["digest"](ref/"proof.tsv")==R["digest"](d/"proof.tsv")
        for x,y in zip(check,R["read"](ref/"table.tsv"),strict=True):
            x=x.copy()
            del x["cpu"],y["cpu"]
            assert x==y,(key,x,y)
    proof=R["read"](d/"proof.tsv")
    print(*key,sum(x["verdict"]=="checked" for x in check),sum(x["verdict"]=="wrong" for x in check),
          sum(int(x["paid"]) for x in check),sum(int(x["conflict"]) for x in proof),
          sum(int(x["entered"]) for x in proof),flush=True)


if __name__=="__main__":
    cli=ArgumentParser(description=__doc__)
    for arg in ("kernel","inputs","raw"):
        cli.add_argument(arg,type=lambda s:Path(s).resolve())
    cli.add_argument("--budget",type=int,default=10_000_000)
    cli.add_argument("--arms",nargs="+",choices=ARMS,default=ARMS)
    cli.add_argument("--methods",nargs="+",choices=(*METHODS,"dependent"),default=METHODS)
    cli.add_argument("--series",nargs="+",default=["first","second"])
    cli.add_argument("--reference",type=Path)
    cli.add_argument("--jobs",type=int,default=2)
    args=cli.parse_args()
    with ThreadPoolExecutor(max_workers=args.jobs) as pool:
        list(pool.map(lambda key:launch(args,key),product(args.series,args.arms,args.methods)))
