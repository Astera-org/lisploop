"""Pairs of unknown computations, used in three different fixed contexts."""
import argparse
import random
import runpy
from pathlib import Path

base = runpy.run_path(str(Path(__file__).with_name("make-guards.py")))
act, render, rule = (base[name] for name in ("act","render","rule"))


def frame(rng):
    seen = set()
    def sample(n, low, high, radius):
        result = []
        while len(result)<n:
            xs = tuple(rng.randint(-radius,radius) for i in range(rng.randint(low,high)))
            if xs not in seen:
                seen.add(xs)
                result.append((xs,rng.randint(-radius,radius)))
        return result
    return [sample(64,2,7,6),sample(16,2,6,5),sample(96,2,6,5),sample(96,7,12,12)]


def start(rng, size):
    if size==1:
        return rng.randrange(2)
    if size==2:
        return ("length","xs")
    if rng.randrange(2):
        return ("at","xs",start(rng,size-2))
    k=rng.randint(1,size-2)
    return (rng.choice(("+","-")),start(rng,k),start(rng,size-1-k))


def read(tree, xs):
    if isinstance(tree,int):
        return tree
    if tree[0]=="length":
        return len(xs)
    if tree[0]=="at":
        i=read(tree[2],xs)
        if not 0<=i<len(xs):
            raise IndexError(i)
        return xs[i]
    a,b=read(tree[1],xs),read(tree[2],xs)
    return a+b if tree[0]=="+" else a-b


def evaluate(left, right, row, branches=None):
    xs,y=row
    def apply(s,x):
        if right[0]=="if":
            value=base["execute"](right,s,[x],branches if branches is not None else set())[0]
        else:
            value=act(right,xs,s,x)
        if abs(value)>10**9:
            raise OverflowError
        return value
    n=read(left,xs)
    state=n
    for x in xs:
        state=apply(state,x)
    return apply(n,y),state,tuple(apply(n,x) for x in xs)


def problems(seed):
    rng=random.Random(seed)
    sample,*checks=frame(rng)
    seen=set()
    for group in range(3):
        count=0
        for trial in range(1,100001):
            if count==32:
                break
            size=(3,5,6)[group]
            if group==2:
                right,_=rule(rng,rng.choice(("item","state")),0)
            else:
                right=base["arithmetic"](rng,group+1)
            if not {"s","x"}<=set(render(right).replace("("," ").replace(")"," ").split()):
                continue
            cost=rng.randint(2,10-size)
            left=start(rng,cost)
            try:
                if len({read(left,xs) for xs,y in sample})<3:
                    continue
                branches=set()
                sig=tuple(evaluate(left,right,row,branches) for row in sample)
                if sig in seen or (group==2 and len(branches)!=2):
                    continue
                if any(len(set(component))<4 for component in zip(*sig)):
                    continue
                rows=[[(r,evaluate(left,right,r)) for r in panel] for panel in checks]
            except (IndexError,OverflowError):
                continue
            seen.add(sig)
            count+=1
            for j,kind in enumerate(("call","fold","each")):
                parts=[tuple((row,answers[j]) for row,answers in panel) for panel in rows]
                yield (":id",len(seen),":kind",":"+kind,":trial",trial,":left",left,":right",right,
                       ":size",size+cost,":rows",parts[0],":test",parts[1],":wide",parts[2])
        if count!=32:
            raise ValueError(f"insufficient diversity: group {group}, {count}")


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("data",type=Path)
    p.add_argument("--seed",type=int,default=20261220)
    args=p.parse_args()
    with args.data.open("x") as out:
        for f in problems(args.seed):
            print(render(f),file=out)
