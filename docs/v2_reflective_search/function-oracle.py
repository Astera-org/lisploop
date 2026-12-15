"""Replay validation generation and add an independent, disjoint pool of observations."""
import argparse
from collections import Counter
from hashlib import sha256
from io import StringIO
import json
from pathlib import Path
from random import Random
import runpy
import subprocess
from tempfile import TemporaryDirectory

D = Path(__file__).resolve().parent
GEN = runpy.run_path(str(D/"make-functions.py"))


def extra(key, seed, evaluate, used, stats):
    rng = Random(f"{seed}/{key}/teacher-20270601")
    rows = []
    while len(rows) < 64:
        xs, = GEN["sample"](rng,1,False,used)
        try:
            rows.append(((xs,),evaluate(xs)))
        except OverflowError:
            stats["large"] += 1
    return rows


def generate(o):
    o.out.mkdir(parents=True)
    index = json.loads((o.data/"index.json").read_text())
    writer = runpy.run_path(str(o.tree/"v2/gates/make-x5-tasks.py"))["writer"]
    rng = Random(f"{o.seed}/validation/grammar")
    original = StringIO()
    stats = Counter()
    recipes = []
    with (o.out/"teacher.sexp").open("x") as dest:
        for i in range(192):
            key = f"validation-{i:05d}"
            info = index[key]
            root = info["root"]
            assert not info["nested"]
            for _ in range(info["draw"]):
                start,body,before = GEN["expression"](rng,root,False)
            assert GEN["render"](GEN["program"](root,start,body,before))==info["expression"]
            recipes.append(f'({key} {info["expression"]})\n')
            evaluate = GEN["interpreter"](root,start,body,before)
            ordinary,other = GEN["frames"](key,o.seed)
            assert not other
            labels = [(name,[((xs,),evaluate(xs)) for xs in data]) for name,data in ordinary]
            used = {xs for _,rows in ordinary for xs in rows}
            assert len(used)==232
            queries = extra(key,o.seed,evaluate,used,stats)
            stats["oracle"]+=len(queries)
            GEN["emit"](writer,original,key,root,labels)
            GEN["emit"](writer,dest,key,root,labels+[(":oracle",queries)])
    raw = (o.data/"validation.sexp").read_bytes()
    assert original.getvalue().encode()==raw
    print("original", sha256(raw).hexdigest(), flush=True)
    print("extended", sha256((o.out/"teacher.sexp").read_bytes()).hexdigest(), flush=True)
    print(dict(sorted(stats.items())),flush=True)
    with TemporaryDirectory() as tmp:
        path=Path(tmp)/"recipes.sexp"
        path.write_text("".join(recipes))
        subprocess.run(["sbcl","--dynamic-space-size","6500","--script",D/"functions-check.lisp",
                        str(o.out.resolve())+"/",path,"teacher"],cwd=o.tree/"v2",check=True)


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("seed",type=int)
    for name in ("data","tree","out"):
        p.add_argument(name,type=Path)
    generate(p.parse_args())
