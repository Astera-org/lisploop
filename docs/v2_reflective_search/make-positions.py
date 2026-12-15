"""Inputs and independent predictions for position-set experiments."""
import argparse
import csv
import random
from pathlib import Path
from itertools import product
from hashlib import sha256

FAMILIES=("multiplicity","earliest","interval","intersection",
          "edge","reverse","neighbour","restrict")


def render(x):
    if isinstance(x,(tuple,list)):
        return "("+" ".join(map(render,x))+")"
    return str(x)


def array(shape,value,here=()):
    if len(here)==len(shape):
        return value(here)
    return tuple(array(shape,value,here+(i,)) for i in range(shape[len(here)]))


def generate(rng,kind,rank,setting):
    axis=rng.randrange(rank)
    other=(axis+rng.randint(1,rank-1))%rank if rank>1 else axis
    values=rng.sample(range(-25,31),8)
    a,b,fill,alt,*extras=values
    seen=set()
    def problem(wide):
        width={1:(6,12),2:(3,8),3:(2,5)}[rank]
        if wide:
            width={1:(15,29),2:(6,12),3:(4,7)}[rank]
        # Filler labels expand independently of the two anchor labels.
        palette=(a,a,b,b,extras[0],extras[1])+(tuple(extras[2:]) if wide else ())
        while True:
            dims=tuple(rng.randint(*width) for _ in range(rank))
            cells={ix:rng.choice(palette) for ix in product(*(range(n) for n in dims))}
            x=array(dims,cells.get)
            if x not in seen:
                seen.add(x)
                break
        def at(ix,d,j):
            return cells[ix[:d]+(j,)+ix[d+1:]]
        def item(ix):
            i,n=ix[axis],dims[axis]
            v=cells[ix]
            seq=[at(ix,axis,j) for j in range(n)]
            if kind=="reverse":
                return seq[-1-i]
            if kind=="neighbour":
                j=i+(1 if setting%2 else -1)
                return seq[j] if v==a and 0<=j<n else v
            if kind=="multiplicity":
                accept=seq.count(v)==1 if setting<2 else seq.count(v)>1
            elif kind=="earliest":
                accept=v not in seq[:i] if setting<2 else v not in seq[i+1:]
            elif kind=="interval":
                accept=a in seq[:i] and a in seq[i+1:]
            elif kind=="intersection":
                second=[at(ix,other,j) for j in range(dims[other])]
                accept=a in seq and (b in second if setting<2 else b not in second)
            elif kind=="edge":
                accept=i==(0 if setting<2 else n-1) and v==a
            else:
                raise ValueError(kind)
            return fill if accept else alt if setting%2 else v
        if kind=="restrict":
            y=tuple(v for i,v in enumerate(x)
                    if (cells[(i,)+(0,)*(rank-1)]==a)==bool(setting%2))
        else:
            y=array(dims,item)
        return (x,),y
    rows=[problem(i>=17) for i in range(29)]
    return (axis,other,*values),rows[:5],rows[5:]


def emit(seed,dest):
    dest.mkdir(parents=True)
    rng=random.Random(seed)
    with ((dest/"given.sexp").open("x") as gf,(dest/"judge.sexp").open("x") as jf,
          (dest/"description.tsv").open("x") as desc):
        writer=csv.writer(desc,delimiter="\t",lineterminator="\n")
        writer.writerow("id rank family setting axis other a b fill alt f1 f2 f3 f4".split())
        prompts=list(product(range(1,4),FAMILIES,range(4)))
        rng.shuffle(prompts)
        for q,(rank,kind,setting) in enumerate(prompts):
            meta,given,checks=generate(rng,kind,rank,setting)
            writer.writerow((q,rank,kind,setting,*meta))
            print(render((q,rank,given)),file=gf)
            print(render((q,rank,checks)),file=jf)
    for path in sorted(dest.iterdir()):
        print(sha256(path.read_bytes()).hexdigest(),"",str(seed)+"/"+path.name)


if __name__=="__main__":
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument("seed",type=int)
    cli.add_argument("dest",type=Path)
    o=cli.parse_args()
    emit(o.seed,o.dest)
