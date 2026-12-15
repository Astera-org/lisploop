"""Paired deployment on the identical frozen dictionaries, from independent kernels."""
from argparse import ArgumentParser
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from hashlib import sha256
import runpy

HERE=Path(__file__).resolve().parent
X=runpy.run_path(str(HERE/"scope-fit.py"))
T=runpy.run_path(str(HERE/"scope-data.py"))
ARM=("wholeDomain","lawRoles")


def launch(opts,trial):
    build,k=trial
    kernel=opts.kernels/build/"v2"
    base=opts.releases/k
    checkpoint=base/"h02.sexp"
    digest=sha256((base/"manifest.json").read_bytes()).hexdigest()
    runpy.run_path(str(kernel/"gates/x5.py"))["verify_checkpoint"](checkpoint)
    dest=opts.raw/build/k
    dest.mkdir(parents=True)
    args=["gates/x5-score.lisp",checkpoint,digest,str(dest)+"/","full","-","1","1",
          "5000000","0","0","1","0","1",str(int(k[0] in "of"))]
    X["checked_program"](args,kernel,dest/"service.log")
    return trial


def check(opts):
    def read(folder):
        d=T["rows"](folder/"tasks.tsv")
        assert len(d)==256
        return [{k:v for k,v in r.items() if k not in ("cpu","allocated","seconds")} for r in d]
    report=[]
    for k in X["NAMES"]:
        a,b=[read(opts.raw/tag/k) for tag in ARM]
        if opts.prior:
            assert a==read(opts.prior/k/"old")
        if opts.reference:
            assert [a,b]==[read(opts.reference/tag/k) for tag in ARM], k
        assert [r["task"] for r in a]==[r["task"] for r in b]
        def paid(r):
            return int(r["search"])+int(r["verification"])
        def count(group,status):
            return sum(x["verdict"]==status for x in group)
        report.append(dict(run=k,n=len(a),identical=sum(x==y for x,y in zip(a,b)),
                           checked0=count(a,"checked"),checked=count(b,"checked"),
                           wrong0=count(a,"wrong"),wrong=count(b,"wrong"),
                           saved=sum(map(paid,a))-sum(map(paid,b))))
    T["write"](opts.table,report)


if __name__=="__main__":
    cli=ArgumentParser(description=__doc__)
    for arg in ("raw","table"):
        cli.add_argument(arg,type=lambda s:Path(s).resolve())
    for arg in ("kernels","releases","prior"):
        cli.add_argument("--"+arg,type=lambda s:Path(s).resolve())
    cli.add_argument("--jobs",type=int,default=2)
    cli.add_argument("--reference",type=Path)
    opts=cli.parse_args()
    if opts.kernels:
        assert opts.releases
        with ThreadPoolExecutor(max_workers=opts.jobs) as workers:
            trials=[(tag,k) for k in X["NAMES"] for tag in ARM]
            for item in workers.map(lambda trial:launch(opts,trial),trials):
                print("Checked",*item,flush=True)
    check(opts)

