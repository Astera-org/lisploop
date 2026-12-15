"""Separate synthesis, judgment and verification of grounded X6 examples."""
from argparse import ArgumentParser
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha256
from pathlib import Path
import csv
import json
import shutil
import subprocess

HERE = Path(__file__).resolve().parent
POLICIES = ("cold","library","calls","passive","short","long","both",
            "name","sample","uniform","namesample")
DATA = ("given.sexp","judge.sexp","recipes.json")
RESULTS = ("answers.sexp","entries.sexp","contexts.sexp","table.tsv")


def digest(path):
    return sha256(path.read_bytes()).hexdigest()


def read(table):
    with table.open() as f:
        return list(csv.DictReader(f, delimiter="\t"))


def compare(a,b, *, timing=False):
    for filename in ("entries.sexp","contexts.sexp"):
        assert digest(a/filename)==digest(b/filename), (a, b, filename)
    left,right=map(lambda t:read(t/"table.tsv"),(a,b))
    assert left and len(left)==len(right)
    for x,y in zip(left,right):
        if not timing:
            del x["cpu"],y["cpu"]
        assert x==y, (a,b,x,y)


def trial(opts, arm):
    dest = opts.dest/arm
    dest.mkdir()
    setup = dict(arm=arm, budget=opts.budget, draw=opts.draw, pin=digest(opts.kernel.parent/"SHA256SUMS"),
                 data={f:digest(opts.data/f) for f in DATA}, client=digest(HERE/"latent.lisp"))
    inputs = opts.data/"given.sexp"
    cmd = ["sbcl","--dynamic-space-size","6800","--script",HERE/"latent.lisp"]
    if opts.judge:
        old = opts.judge/arm
        record = json.loads((old/"manifest.json").read_text())
        assert record["settings"]==setup
        for f in RESULTS:
            assert record["results"][f]==digest(old/f)
            if f!="table.tsv":
                shutil.copyfile(old/f,dest/f)
    else:
        with (dest/"learn.log").open("x") as f:
            subprocess.run([*cmd,"solve",inputs,str(dest)+"/",arm,str(opts.budget),str(opts.draw)],
                           cwd=opts.kernel,stdout=f,stderr=-2,check=True)
    with (dest/"judge.log").open("x") as f:
        subprocess.run([*cmd,"judge",inputs,str(dest)+"/",opts.data/"judge.sexp"],
                       cwd=opts.kernel,stdout=f,stderr=-2,check=True)
    record = dict(settings=setup,results={f:digest(dest/f) for f in RESULTS})
    (dest/"manifest.json").write_text(json.dumps(record,indent=2)+"\n")
    if opts.reference or opts.judge:
        prev = (opts.reference or opts.judge)/arm
        assert json.loads((prev/"manifest.json").read_text())["settings"]==setup
        compare(prev,dest,timing=bool(opts.judge))
    table = read(dest/"table.tsv")
    for item in table:
        assert int(item["search"])<=opts.budget
    def count(v):
        return sum(r["verdict"]==v for r in table)
    print(arm,len(table),count("checked"),count("wrong"),sum(int(r["paid"]) for r in table),flush=True)


if __name__=="__main__":
    cli=ArgumentParser(description=__doc__)
    for arg in ("kernel","data","dest"):
        cli.add_argument(arg,type=lambda s:Path(s).resolve())
    cli.add_argument("--budget",type=int,default=10_000_000)
    cli.add_argument("--draw",type=int,default=1811)
    cli.add_argument("--jobs",type=int,default=2)
    cli.add_argument("--arms",choices=POLICIES,nargs="+",default=POLICIES)
    either=cli.add_mutually_exclusive_group()
    either.add_argument("--reference",type=lambda s:Path(s).resolve(),help="Repeat solver and compare")
    either.add_argument("--judge",type=lambda s:Path(s).resolve(),help="Check saved programs")
    options=cli.parse_args()
    assert len(set(options.arms))==len(options.arms)
    options.dest.mkdir(parents=True,exist_ok=True)
    with ThreadPoolExecutor(max_workers=options.jobs) as pool:
        list(pool.map(lambda arm:trial(options,arm),options.arms))
