"""Observe all accepted programs on dense sets and the paired X5 support."""
from argparse import ArgumentParser
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha256
from itertools import product
from pathlib import Path
from random import Random
import json
import runpy
from tempfile import TemporaryDirectory

D=Path(__file__).resolve().parent
S=runpy.run_path(str(D/"required-report.py"))
A=runpy.run_path(str(D/"make-functions.py"))
B=runpy.run_path(str(D/"make-latent.py"))
X=S["K"]["X"]
FIVE=range(-2,3)


def x5box(o,folder):
    writer=runpy.run_path(str(o.kernel/"gates/make-x5-tasks.py"))["writer"]
    index=json.loads((o.data/"index.json").read_text())
    rng=Random("20270201/transfer/grammar")
    inputs=[xs for n in (2,3,4) for xs in product(FIVE,repeat=n)]
    inputs+=[(x,)*n for n in (8,11,14) for x in (-15,0,15)]
    inputs+=[tuple(x*(-1)**i for i in range(n)) for n in (8,11,14) for x in (-15,15)]
    assert len(inputs)==len(set(inputs))==790
    skipped=0
    with (folder/"x5.sexp").open("x") as f:
        for i in range(128):
            key=f"transfer-{i:05d}"
            r=index[key]
            for _ in range(r["draw"]):
                args=r["root"], *A["expression"](rng,r["root"],r["nested"])
            assert A["render"](A["program"](*args))==r["expression"]
            fn=A["interpreter"](*args)
            pairs=[]
            for xs in inputs:
                try:
                    pairs.append(((xs,),fn(xs)))
                except OverflowError:
                    skipped+=1
            A["emit"](writer,f,key,r["root"],[(":rows",pairs)])
    return 128*len(inputs)-skipped,skipped


def source(o,draw):
    base=o.artifacts if draw=="third" else o.latent
    return base/draw/"data"


def x6box(o,folder,draw):
    spec=runpy.run_path(str(o.kernel/"gates/make-x6-transfer.py"))
    tasks=json.loads((source(o,draw)/"recipes.json").read_text())
    count=0
    with (folder/(draw+".sexp")).open("x") as f:
        for i,item in enumerate(tasks):
            assert item["id"]==i
            inputs=[(a,xs) for n in range(4) for xs in product(FIVE,repeat=n)
                    for a in (FIVE if item["initial"] else [0])]
            count+=len(inputs)
            f.write(B["problem"](spec,item,inputs))
    return count,0


def test(o,folder,group):
    x5=group in X["NAMES"]
    if x5:
        source_file,_=X["origin"](o,group)
        folder_in=o.artifacts/"held"/group
        paths=[o.data/(name+".sexp") for name in ("transfer","shift")]
        challenge=folder/"x5.sexp"
        keys=[("joint",folder_in)]
    else:
        folder_in=o.artifacts/"raw"/group
        paths=[source(o,group)/(name+".sexp") for name in ("given","judge")]
        challenge=folder/(group+".sexp")
        keys=[(arm,folder_in/arm) for arm in S["K"]["ARMS"]]
        source_file=folder_in/"calls/base/entries.sexp"
    given=folder/(group+".fits")
    result=o.out/(group+".tsv")
    terms={}
    with given.open("x") as f:
        for arm,base in keys:
            for m in S["METHODS"]:
                if not x5:
                    assert source_file.read_bytes()==(base/m/"entries.sexp").read_bytes()
                for i,r in enumerate(S["load"](base,m,x5)):
                    if r["miss"]:
                        continue
                    wide="t" if x5 and i>=128 else "nil"
                    label=r["id"]
                    name=arm+"-"+m
                    terms[name,label]=r["verdict"]
                    print(f"({name} {label} {i%128} {wide} {r['program']} {r['verdict']})",file=f)
    X["checked_program"]([D/"required-stress.lisp","x5" if x5 else "x6",source_file,*paths,
                          challenge,given,result],o.kernel,folder/(group+".log"))
    actual=S["rows"](result)
    assert len(actual)==len(terms)
    assert {(r["setting"],r["id"]):("checked" if r["original"]=="nil" else "wrong")
            for r in actual}==terms
    print(group,len(terms),sum(r["box"]!="nil" for r in actual),flush=True)

def main(o):
    o.out.mkdir(parents=True)
    with TemporaryDirectory() as tmp:
        folder=Path(tmp)
        jobs=["first","second","third",*X["NAMES"]]
        info=[]
        for key in ("x5","first","second","third"):
            n,skipped=x5box(o,folder) if key=="x5" else x6box(o,folder,key)
            info.append(dict(group=key,examples=n,skipped=skipped,
                             digest=sha256((folder/(key+".sexp")).read_bytes()).hexdigest()))
        S["write"](o.out/"inputs.tsv",info)
        with ThreadPoolExecutor(max_workers=o.jobs) as group:
            list(group.map(lambda k:test(o,folder,k),jobs))


if __name__=="__main__":
    cli=ArgumentParser(description=__doc__)
    for arg in ("kernel","releases","data","out"):
        cli.add_argument(arg,type=lambda s:Path(s).resolve())
    cli.add_argument("--artifacts",type=Path,default=D/"results/required")
    cli.add_argument("--latent",type=Path,default=D/"results/latent")
    cli.add_argument("--checkpoint",default="h02")
    cli.add_argument("--jobs",type=int,default=2)
    main(cli.parse_args())
