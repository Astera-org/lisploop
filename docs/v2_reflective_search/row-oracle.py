"""Regenerate the row tasks and add 32 disjoint teacher observations."""
from collections import Counter
from hashlib import sha256
from pathlib import Path
from random import Random
import argparse
import runpy
import subprocess

D = Path(__file__).resolve().parent
make_rows = runpy.run_path(str(D / "lift-oracle.py"))["task_rows"]


def generate(o, panel, seed, extra):
    module = "joint" if panel=="pairs" else panel
    gen = runpy.run_path(str(D/("make-"+module+".py")))
    render = gen["render"]
    stats,rng,full=Counter(),Random(extra),[]
    question = o.out/(panel+".sexp")
    with question.open("x") as file:
        for form in gen["problems"](seed):
            full.append(render(form))
            d=dict(zip(form[::2],form[1::2],strict=True))
            oracle=make_rows(gen,panel,d,rng,stats)
            bare=tuple(z for key in (":id",":kind",":case",":rows",":test",":wide")
                       if key in d for z in (key,d[key]))
            print(render(bare+(":oracle",oracle)),file=file)
    source=o.data/(panel+".sexp")
    assert source.read_text().splitlines()==full and stats["kept"]==32*len(full)
    print(panel,len(full),stats["kept"],stats["duplicate"],stats["undefined"],
          sha256(question.read_bytes()).hexdigest(),sep="\t",flush=True)
    subprocess.run(["sbcl","--dynamic-space-size","6500","--script",D/"row-oracle.lisp",
                    source.resolve(),question.resolve()],cwd=o.tree/"v2",check=True)


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    for path in ("data","tree","out"):
        p.add_argument(path,type=Path)
    p.add_argument("--base",type=int,default=20261230)
    p.add_argument("--offset",type=int,default=2)
    p.add_argument("--seed",type=int,default=20270731)
    o=p.parse_args()
    o.out.mkdir(parents=True)
    generate(o,"recurrences",o.base,o.seed)
    generate(o,"pairs",o.base+o.offset,o.seed+1)
