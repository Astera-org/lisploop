"""Select a value on a computed predicate. Include a deliberately misleading shift."""
import argparse
import random
import runpy
from pathlib import Path

guards = runpy.run_path(str(Path(__file__).with_name("make-guards.py")))
render, execute = guards["render"], guards["execute"]


def frame(rng):
    seen = set()

    def sample(n, low, high, radius, include_zero=False):
        result = []
        while len(result) < n:
            values = [rng.randint(-radius, radius) for _ in range(rng.randint(low, high))]
            if include_zero:
                values[rng.randrange(len(values))] = 0
            xs = tuple(values)
            if xs not in seen:
                seen.add(xs)
                result.append(xs)
        return result

    return (sample(64, 2, 7, 6), sample(16, 2, 6, 5), sample(16, 2, 6, 5, True),
            sample(96, 2, 6, 5), sample(96, 7, 12, 12))


def rule(rng, group):
    depth = rng.randrange(1,3)
    leaves = ["s", "x"] + [rng.choice(("s","x",0,1)) for _ in range(depth)]
    if group == "ambient":
        leaves[-1] = ("length", "xs")
    rng.shuffle(leaves)
    while len(leaves)>2:
        a, b = rng.sample(range(len(leaves)),2)
        term = (rng.choice(("+","-","*")),leaves[a],leaves[b])
        leaves = [item for i,item in enumerate(leaves) if i not in (a,b)] + [term]
    body = ("if",(rng.choice(("<","=")),*leaves),*rng.sample(("s","x"),2))
    return body, 6 + 2*depth + (group=="ambient")


def tasks(seed):
    rng = random.Random(seed)
    generation, normal, shifted, near, far = frame(rng)
    seen = set()
    for group in ("first","second","ambient","shifted"):
        shift = group=="shifted"
        index = int(group=="second")
        start = 0 if shift else ("at","xs",index)
        count = 0
        for i in range(1,100001):
            if count==32:
                break
            body, size = rule(rng,group)
            paths = set()
            sig = tuple(execute(body, 0 if shift else xs[index], xs, paths)[0] for xs in generation)
            if len(paths)!=2 or len(set(sig))<4 or sig in seen:
                continue
            if any(all(y==xs[k] for y,xs in zip(sig,generation)) for k in (0,1,-1)):
                continue
            if shift and not any(y not in xs for y,xs in zip(sig,generation)):
                continue
            seen.add(sig)
            count += 1
            blocks = [[(xs,execute(body, 0 if shift else xs[index], xs, set())) for xs in sample]
                      for sample in (shifted if shift else normal, near, far)]
            for j, label in enumerate(("last","trace")):
                pairs = [tuple(((xs,),answer[j]) for xs,answer in block) for block in blocks]
                yield (":id",len(seen),":case",":"+label,":group",":"+group,
                       ":trial",i,":size",size,":body",body,":start",start,
                       ":rows",pairs[0],":test",pairs[1],":wide",pairs[2])
        assert count==32


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("file",type=Path)
    p.add_argument("--seed",type=int,default=20261221)
    o = p.parse_args()
    with o.file.open("w") as stream:
        for form in tasks(o.seed):
            print(render(form),file=stream)
