"""Reuse the selector rules with a disjoint oracle for each scalar task."""
import random
import runpy
import sys
from pathlib import Path

g = runpy.run_path(str(Path(__file__).with_name("make-select.py")))


def samples(seed=20261222):
    rng = random.Random(seed)
    for task in g["tasks"](20261221):
        d = dict(zip(task[0::2],task[1::2]))
        if d[":case"]!=":last":
            continue
        known = {xs for tag in (":rows",":test",":wide") for (xs,),y in d[tag]}
        assert len(known)==208
        rows=[]
        for low,high,radius in [(2,6,5),(7,12,12)]*32:
            while True:
                xs=tuple(rng.randint(-radius,radius) for _ in range(rng.randint(low,high)))
                if xs not in known:
                    known.add(xs)
                    break
            s=d[":start"]
            y=g["execute"](d[":body"],s if s==0 else xs[s[2]],xs,set())[0]
            rows.append(((xs,),y))
        yield task+(":oracle",tuple(rows))


if __name__=="__main__":
    with Path(sys.argv[1]).open("w") as stream:
        for row in samples():
            print(g["render"](row),file=stream)
