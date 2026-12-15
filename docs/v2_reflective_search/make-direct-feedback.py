"""Use a fresh oracle after fixing all 160 rules and scoring inputs."""
from pathlib import Path
import random
import runpy
import sys

g=runpy.run_path(str(Path(__file__).with_name("make-direct.py")))


def samples(seed):
    rng=random.Random(seed)
    recent=None
    for form in g["tasks"](20261223):
        d=dict(zip(form[0::2],form[1::2]))
        if d[":id"]!=recent:
            recent=d[":id"]
            body=d[":body"]
            assert body[0]=="if"
            pred=body[1]
            seen={args[:2] for label in (":rows",":test",":wide") for args,y in d[label]}
            assert len(seen)==208
            inputs=[]
            for span,lo,hi in [(9,2,7),(49,8,18)]*32:
                def number():
                    return rng.randint(-span,span)

                def sequence():
                    return tuple(number() for _ in range(rng.randint(lo,hi)))
                while True:
                    args=number(),number()
                    if args not in seen:
                        seen.add(args)
                        break
                inputs.append((*args,number(),number(),sequence(),sequence()))
        role=d[":case"][1:]
        extra=tuple(g["data"](role,g["guard_on"](pred,*row),*row) for row in inputs)
        yield (*form,":oracle",extra,":group",d[":case"])


if __name__=="__main__":
    with Path(sys.argv[1]).open("w") as stream:
        for item in samples(20261224):
            print(g["render"](item),file=stream)
