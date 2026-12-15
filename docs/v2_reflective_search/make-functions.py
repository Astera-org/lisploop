"""Independent population of typed sequence operations for the integrated X5 trial."""
from argparse import ArgumentParser
from collections import Counter
from hashlib import sha256
import json
from operator import add, sub, mul, lt, eq
from pathlib import Path
from random import Random
import runpy

ROOTS = ("fold", "scan", "tabulate", "where")
ARITH = {"+": add, "-": sub, "*": mul, "=": eq, "<": lt}
START = (0, 1, "n", "first")


def render(e):
    return "("+" ".join(map(render,e))+")" if isinstance(e, tuple) else str(e)


def depth(t):
    return 1+max(map(depth,t[1:])) if isinstance(t,tuple) and len(t)>1 else 0


def translate(tree, names):
    if not isinstance(tree, tuple):
        return names.get(tree,tree)
    return tuple(translate(e,names) for e in tree)


def program(root, seed, body, before):
    names={"n":("length","xs"),"first":("at","xs",0)}
    ys="xs"
    if before is not None:
        item=translate(before,dict(names,x=("at","xs","i")))
        ys=("tabulate",names["n"],("lambda",("i",),item))
    if root in ("scan","fold"):
        return (root,translate(seed,names),("lambda",("s","x"),translate(body,names)),ys)
    # Rebind the index for a nested tabulation.
    ys=translate(ys,{"i":"j"})
    return root,names["n"],("lambda",("i",),translate(body,dict(names,x=("at",ys,"i"))))


def operation(e):
    if e=="n":
        return lambda xs,i,x,s: len(xs)
    if e=="first":
        return lambda xs,i,x,s: xs[0]
    if e=="x":
        return lambda xs,i,x,s: x
    if e=="i":
        return lambda xs,i,x,s: i
    if e=="s":
        return lambda xs,i,x,s: s
    if isinstance(e,int):
        return lambda xs,i,x,s: e
    op,*args=e
    if op=="if":
        test,yes,no=map(operation,args)
        return lambda *v: (yes if test(*v) else no)(*v)
    f,g=map(operation,args)
    fn=ARITH[op]
    return lambda *v: fn(f(*v),g(*v))


def interpreter(root, seed, body, before):
    f,init=operation(body),operation(seed)
    g=operation(before) if before is not None else None

    def apply(xs):
        s=init(xs,0,0,0)
        out=[]
        for i,x in enumerate(xs):
            if g:
                x=g(xs,i,x,0)
            y=f(xs,i,x,s)
            if abs(y)>10**9:
                raise OverflowError
            if root=="where":
                if y:
                    out.append(i)
            else:
                out.append(y)
            if root in ("fold","scan"):
                s=y
        return s if root=="fold" else tuple(out)

    return apply


def arithmetic(rng,atoms,n):
    if not n:
        return rng.choice(atoms)
    left=rng.randrange(n)
    return (rng.choice(("+","-","*")),arithmetic(rng,atoms,left),arithmetic(rng,atoms,n-left-1))


def predicate(rng,atoms,n):
    left=rng.randrange(n+1)
    return (rng.choice(("<","<","=")),arithmetic(rng,atoms,left),arithmetic(rng,atoms,n-left))


def expression(rng,root,nested):
    state=root in ("fold","scan")
    atoms=["x", "x", *START]+(["s","s"] if state else ["i","i"])
    while True:
        n=rng.randrange(5)
        if root=="where":
            body=predicate(rng,atoms,n)
        elif rng.randrange(2):
            p=rng.randrange(n+1)
            q=rng.randrange(n-p+1)
            body=("if",predicate(rng,atoms,p),arithmetic(rng,atoms,q),arithmetic(rng,atoms,n-p-q))
        else:
            body=arithmetic(rng,atoms,n+1)
        tokens=render(body).replace(")"," ").split()
        if "x" in tokens and (not state or "s" in tokens):
            break
    before=None
    if nested:
        # A non-identity expression in the input element, evaluated for
        # every position before the main operation. No intermediate rows.
        other=rng.choice(("i","n","first",1,"x"))
        a,b=rng.sample(("x",other),2)
        before=(rng.choice(("+","*") if other=="x" else ("+","-","*")),a,b)
        if before[0]=="*" and other==1:
            before=("+",a,b)
    return rng.choice(START) if state else 0,body,before


def sample(rng,n,wide,used):
    low,high,radius=(8,14,15) if wide else (2,7,6)
    rows=[]
    while len(rows)<n:
        xs=tuple(rng.randint(-radius,radius) for _ in range(rng.randint(low,high)))
        if xs not in used:
            used.add(xs)
            rows.append(xs)
    return rows


def frames(key,seed):
    stream=key.split("-")[0]
    rng=Random(f"{seed}/{key}/examples")
    seen=set()
    def panel(wide):
        return [(":rows",sample(rng,32,wide,seen)),(":held-out",sample(rng,200,wide,seen))]
    if stream=="transfer":
        return panel(False),panel(True)
    train=stream=="stream"
    given=[(":rows",sample(rng,32,False,seen))]
    if train:
        given.append((":more-rows",sample(rng,64,False,seen)))
    given.append((":judging",sample(rng,200,False,seen)))
    return given,[(":held-out",sample(rng,200,True,seen))] if train else []


def emit(writer, out, key, root, panel, challenge=False):
    ret=":int" if root=="fold" else "(:seq :int)"
    out.write(f"(:name {key}")
    if not challenge:
        out.write(f" :params ((xs (:seq :int))) :returns {ret}")
    out.write("\n")
    for name,rows in panel:
        writer["write_rows"](out,name,rows)
    out.write(")\n")


def exclusions(source, probes, fingerprint, seen, stats, every_split=False):
    """Recover accepted teachers by replaying their original grammar draws."""
    previous = set()
    for n,(seed,path) in enumerate(source):
        data = json.loads((Path(path)/"index.json").read_text())
        blocks = ("transfer","validation","stream") if n==0 or every_split else ("validation",)
        for split in blocks:
            rng = Random(f"{int(seed)}/{split}/grammar")
            items = [v for k,v in sorted(data.items()) if k.startswith(split+"-")]
            if every_split and split=="stream" and not items:
                continue  # Some previous draws generated no training stream.
            assert items
            for row in items:
                root = row["root"]
                for i in range(row["draw"]):
                    start,body,before = expression(rng,root,row["nested"])
                text = render(program(root,start,body,before))
                assert text==row["expression"]
                previous.add(text)
                stats["replayed"]+=1
                f = interpreter(root,start,body,before)
                try:
                    signature = fingerprint(f(xs) for xs in probes)
                except OverflowError:
                    stats["prior_overflow"]+=1
                    continue
                if signature not in seen:
                    stats["excluded"]+=1
                seen.add(signature)
    return previous


def make(out, source, seed=20270201, stream=2000, exclude=(), exclude_every_split=False):
    out.mkdir(parents=True)
    x5=runpy.run_path(str(source))
    writer,seq=x5["writer"],x5["seq"]
    writer["library_tasks"](out/"catalog.sexp",training_only=True)
    index,stats={},Counter()
    probes=sample(Random(seed),80,False,set())+sample(Random(-seed),48,True,set())
    def fingerprint(ys):
        return sha256(repr(tuple(ys)).encode()).hexdigest()
    seen={fingerprint(probes)}
    for name,types,_,fn in seq.OPS:
        if len(types)==1 and types[0]==seq.L:
            seen.add(fingerprint(fn(xs) for xs in probes))
    previous = exclusions(exclude,probes,fingerprint,seen,stats,exclude_every_split)
    with (out/"retention.sexp").open("x") as extra,(out/"shift.sexp").open("x") as shifted:
        x5["catalog_challenges"](extra,seed)
        for split,amount in (("transfer",128),("validation",192),("stream",stream)):
            rng=Random(f"{seed}/{split}/grammar")
            with (out/(split+".sexp")).open("x") as out_file:
                for i in range(amount):
                    root=ROOTS[i%4]
                    nested=split=="transfer" and i%16>=12
                    key=f"{split}-{i:05d}"
                    ordinary,second=frames(key,seed)
                    for attempt in range(100000):
                        start,body,before=expression(rng,root,nested)
                        evaluate=interpreter(root,start,body,before)
                        def labels(panel):
                            return [(name,[((xs,),evaluate(xs)) for xs in data]) for name,data in panel]
                        try:
                            signature=tuple(map(evaluate,probes))
                            stamp=fingerprint(signature)
                            if len(set(signature))<8 or stamp in seen:
                                stats["duplicate_or_trivial"]+=1
                                continue
                            if nested:
                                plain=interpreter(root,start,body,None)
                                if signature==tuple(map(plain,probes)):
                                    stats["unchanged"]+=1
                                    continue
                            rows,more=labels(ordinary),labels(second)
                        except OverflowError:
                            stats["large"]+=1
                            continue
                        break
                    else:
                        raise RuntimeError(f"Exhausted {key}")
                    seen.add(stamp)
                    term=program(root,start,body,before)
                    assert render(term) not in previous
                    index[key]=dict(expression=render(term),depth=depth(term),root=root,nested=nested,
                                    signature=stamp,draw=attempt+1)
                    emit(writer,out_file,key,root,rows)
                    if split=="stream":
                        emit(writer,extra,key,root,more,True)
                    elif split=="transfer":
                        pair=f"shift-{i:05d}"
                        index[pair]=index[key]
                        emit(writer,shifted,pair,root,more)
                    stats[split]+=1
    (out/"index.json").write_text(json.dumps(index,sort_keys=True,indent=1)+"\n")
    files=sorted([out/"index.json",*out.glob("*.sexp")])
    with (out/"SHA256SUMS").open("x") as f:
        for p in files:
            print(sha256(p.read_bytes()).hexdigest(),p.name,sep="  ",file=f)
    print(dict(sorted(stats.items())))


if __name__=="__main__":
    cli=ArgumentParser(description=__doc__)
    cli.add_argument("out",type=Path)
    cli.add_argument("source",type=Path,help="Path to gates/make-x5-tasks.py in the pinned sources")
    cli.add_argument("--stream",type=int,default=2000)
    cli.add_argument("--seed",type=int,default=20270201)
    cli.add_argument("--exclude",nargs=2,metavar=("SEED","DIR"),action="append",default=[],
                     help="Exclude prior expressions on this probe panel. First run in full, later validations only.")
    cli.add_argument("--exclude-every-split",action="store_true",
                     help="Replay all prior expressions, including all transfer sets and available training streams")
    make(**vars(cli.parse_args()))
