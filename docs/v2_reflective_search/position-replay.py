"""Recheck archived position programs, optionally regenerating them first."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from subprocess import run
import argparse

HERE=Path(__file__).resolve().parent


def replay(path,opts):
    folder=path.parent
    build,protocol=folder.name.split("_")
    inputs=opts.data.resolve()/folder.parent.name
    work=opts.dest.resolve()/folder.parent.name/folder.name
    work.mkdir(exist_ok=True,parents=True)
    cwd=opts.kernels.resolve()/build/"v2"
    vm=["sbcl","--dynamic-space-size","7000","--script",HERE/"position-run.lisp"]
    given=inputs/"given.sexp"
    result=path
    if opts.solve:
        result=work/path.name
        with (work/(path.stem+".log")).open("x") as log:
            run([*vm,protocol,given,result,path.stem,"5000000"],cwd=cwd,check=True,stderr=log)
        assert result.read_bytes()==path.read_bytes(),path
    actual=work/(path.stem+".tsv")
    run([*vm,"verify",given,result,inputs/"judge.sexp",actual],cwd=cwd,check=True)
    assert actual.read_bytes()==path.with_suffix(".tsv").read_bytes(),path
    return path.relative_to(opts.raw.resolve())


if __name__=="__main__":
    cli=argparse.ArgumentParser(description=__doc__)
    for x in ("data","raw","kernels","dest"):
        cli.add_argument(x,type=Path)
    cli.add_argument("--jobs",type=int,default=2)
    cli.add_argument("--solve",action="store_true")
    args=cli.parse_args()
    args.dest.mkdir(parents=True)
    inputs=sorted(args.raw.resolve().glob("*/*/*.sexp"))
    assert len(inputs)==(20 if (args.raw/"20271127").exists() else 24)
    with ThreadPoolExecutor(max_workers=args.jobs) as jobs:
        for done in jobs.map(lambda p:replay(p,args),inputs):
            print(done,flush=True)
