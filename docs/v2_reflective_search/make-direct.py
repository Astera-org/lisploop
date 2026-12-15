"""Use the same predicate on five kinds of data. No recurrence is required."""
import random
import runpy
import sys
from pathlib import Path

g=runpy.run_path(str(Path(__file__).with_name("make-select.py")))
render=g["render"]
seq=(":seq",":int")
forms=("self","other","vector","indexed","shift")


def points(rng):
    used=set()

    def sample(n,span,lo,hi):
        rows=[]

        def value():
            return rng.randint(-span,span)

        def sequence():
            return tuple(value() for _ in range(rng.randint(lo,hi)))
        while len(rows)<n:
            pair=(value(),value())
            if pair in used:
                continue
            used.add(pair)
            rows.append((*pair,value(),value(),sequence(),sequence()))
        return rows

    return sample(128,20,2,7),sample(16,9,2,7),sample(96,9,2,7),sample(96,49,8,18)


def sample_guard(rng,depth):
    leaves=["x","y"]+[rng.choice(("x","y",0,1)) for _ in range(depth)]
    rng.shuffle(leaves)
    while len(leaves)>2:
        a,b=rng.sample(range(len(leaves)),2)
        expr=rng.choice(("+","-","*")),leaves[a],leaves[b]
        leaves=[v for i,v in enumerate(leaves) if i not in (a,b)]+[expr]
    return rng.choice(("<","=")),*leaves


def guard_on(tree,x,y,*_):
    if tree=="x":
        return x
    if tree=="y":
        return y
    if type(tree)==int:
        return tree
    op,l,r=tree
    a,b=guard_on(l,x,y),guard_on(r,x,y)
    return {"+":a+b,"-":a-b,"*":a*b,"<":a<b,"=":a==b}[op]


def data(kind,condition,x,y,u,v,xs,ys):
    suffix,yes,no={"self":((),x,y), "other":((u,v),u,v),
                   "vector":((xs,ys),xs,ys), "indexed":((xs,),xs[0],xs[1]),
                   "shift":((),x+1,y-1)}[kind]
    return ((x,y)+suffix,yes if condition else no)


def task(kind,pred,depth,panels):
    params=(("x",":int"),("y",":int"))
    post,left,right={"self":((),"x","y"), "other":((("u",":int"),("v",":int")),"u","v"),
                     "vector":((("u",seq),("v",seq)),"u","v"),
                     "indexed":((("xs",seq),),0,1),
                     "shift":((),("+","x",1),("-","y",1))}[kind]
    body=("if",pred,left,right)
    size=6+depth*2
    if kind=="indexed":
        body=("at","xs",body)
        size+=2
    if kind=="shift":
        size+=4
    yield from (":case",":"+kind,":params",params+post,":returns",seq if kind=="vector" else ":int",
                ":body",body,":size",size)
    for label,panel in zip((":rows",":test",":wide"),panels):
        yield from (label,tuple(data(kind,guard_on(pred,*r),*r) for r in panel))


def tasks(seed):
    rng=random.Random(seed)
    generate,*panels=points(rng)
    signatures=set()
    for i in range(1,33):
        depth=1 if i<=16 else 2
        while True:
            pred=sample_guard(rng,depth)
            signature=tuple(guard_on(pred,*r) for r in generate)
            if 12<=sum(signature)<=116 and signature not in signatures:
                break
        signatures.add(signature)
        for kind in forms:
            yield (":id",i,*task(kind,pred,depth,panels))


if __name__=="__main__":
    with Path(sys.argv[1]).open("w") as stream:
        for form in tasks(20261223):
            print(render(form),file=stream)
