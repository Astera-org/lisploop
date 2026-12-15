"""Ground specializations of higher-order tasks for an ordinary discovery stream.

The teacher generates only input/output pairs and a separate recipe index.
No previously synthesized program participates in generation. See protocol.md.
"""
from argparse import ArgumentParser
from collections import Counter
from hashlib import sha256
import json
from pathlib import Path
from random import Random
import runpy
import subprocess
import tempfile

D = Path(__file__).resolve().parent
L = runpy.run_path(str(D/"make-latent.py"))
F = runpy.run_path(str(D/"make-functions.py"))
FAMILIES = ("unary", "sequence", "scalar")
SEED = 20280201
TOTAL = {"transfer": 144, "validation": 192, "stream": 1920}
PROBE = L["PROBE"]
PRIOR = (20270201, 20270428, 20270711)


def digest(outputs):
    return sha256(repr(tuple(outputs)).encode()).hexdigest()


def exclusions(paths, x5, stats):
    # Two separate exclusion frames. One is exactly the small frame
    # used by the ground X6 pilots. In the other, the sequence is never
    # empty, as some earlier tasks read the first item.
    old = [D/"results/latent"/k for k in ("pilot","first","second")]
    old += [D/"results/required/third"]
    old += [D/"results/dependent/teachers"/k for k in ("fourth","fifth")]
    used = {item["fingerprint"] for p in old
            for item in json.loads((p/"data/recipes.json").read_text())}
    assert len(used) == 504
    frame = F["sample"](Random(SEED),80,False,set())+F["sample"](Random(-SEED),48,True,set())
    earlier = {digest(frame)}
    for _,types,_,fn in x5["seq"].OPS:
        if list(types) == [x5["seq"].L]:
            earlier.add(digest(fn(xs) for xs in frame))
    F["exclusions"](list(zip(PRIOR,paths,strict=True)), frame, digest, earlier, stats, True)
    return used, frame, earlier


def functions(item):
    p = L["UNARY" if item["family"]=="unary" else "BINARY"][item["p"]]
    return p,L["UNARY"][item["q"]]


def generate(x6, used, frame, earlier, stats):
    """Filter by finite behavior. Finish each shorter pool before the next."""
    selected = {split:[] for split in TOTAL}
    for cost in (2,3,4):
        seen = set()
        for group in FAMILIES:
            targets = {2: [("stream",32)], 3: [("transfer",24), ("validation",64), ("stream",608)],
                       4: [("transfer",24)]}[cost]
            wanted = [split for split,n in targets for _ in range(n)]
            rng = Random(f"{SEED}/{group}/{cost}")
            rng.shuffle(wanted)
            pool = list(L["candidates"](x6, group, cost))
            rng.shuffle(pool)
            for tree,pname,qname,initial in pool:
                item = dict(tree=tree, p=pname, q=qname, initial=initial, family=group, cost=cost)
                p,q = functions(item)
                values = L["signature"](tree,p,q)
                key = digest(values)
                # Also mark aliases of ineligible shorter expressions.
                seen.add(key)
                if not wanted:
                    if cost == 4:
                        break
                    continue
                if key in used or len(set(values)) < 3:
                    continue
                if (values == tuple(xs for _,xs in PROBE) or values == tuple(a for a,_ in PROBE)
                    or values == L["signature"](tree,p,lambda x:x)
                    or values == L["signature"](tree,lambda x,*args:x,q)
                    or values == tuple(L["evaluate"](tree,p,q,a,(0,)*len(xs)) for a,xs in PROBE)
                    or (initial and values == tuple(L["evaluate"](tree,p,q,0,xs) for a,xs in PROBE))):
                    continue
                if not initial and digest(L["evaluate"](tree,p,q,0,xs) for xs in frame) in earlier:
                    stats["matches_previous_x5"] += 1
                    used.add(key)
                    continue
                # Bound all inputs on both ranges, independently of the actual rows.
                if bound(tree,pname,qname) >= 2**60:
                    stats["large"] += 1
                    continue
                used.add(key)
                selected[wanted.pop()].append(dict(item,signature=key))
            assert not wanted, (cost, group, len(wanted))
        used.update(seen)
    for split,items in selected.items():
        assert len(items)==TOTAL[split]
        Random(f"{SEED}/{split}/order").shuffle(items)
    return selected


def bound(tree, first, second):
    """Conservative bound on the absolute value of a result element."""
    if isinstance(tree,str):
        return 15
    op,*args = tree
    a,*rest = [bound(t,first,second) for t in args]
    if op in ("q","point","p"):
        name = second if op!="p" else first
        if name=="square":
            return a*a
        return {"inc":a+1,"dec":a+1,"reverse":a+1,"complement":a+1,"plus2":a+2,
                "minus2":a+2,"triple":3*a,"double":2*a,"bit":1,"mod3":2,
                "low":max(1,a),"high":max(1,a)}.get(name,a)
    def both(name,x,y):
        if name=="*":
            return x*y
        if name in ("min","max"):
            return max(x,y)
        return x+y+(x if name=="acc" else y if name=="twice" else 0)
    if op in ("left","right","reduce","flipped"):
        s = 15
        for _ in range(14):
            s = both(first,s,a) if op in ("left","reduce") else both(first,a,s)
            if s >= 2**60:
                return s
        return s
    return both(first if op in ("zip","pair") else op,a,rest[0])


def as_program(item):
    """Lower to the ordinary basis. Index a pointwise result at its use."""
    p,q = item["p"],item["q"]
    def unary(name,x):
        return {"inc":("+",x,1), "dec":("-",x,1), "neg":("-",0,x), "double":("+",x,x),
                "square":("*",x,x), "reverse":("-",1,x), "plus2":("+",x,2), "minus2":("-",x,2),
                "triple":("*",x,3), "norm":("if",("<",x,0),("-",0,x),x),
                "positive":("if",("<",x,0),0,x), "bit":("mod",x,2), "low":("if",("<",x,1),x,1),
                "complement":("-",-1,x), "mod3":("mod",x,3), "high":("if",("<",x,1),1,x)}[name]
    def binary(name,x,y):
        return {"+":("+",x,y), "-":("-",x,y), "swap":("-",y,x), "*":("*",x,y),
                "min":("if",("<",x,y),x,y), "max":("if",("<",x,y),y,x),
                "twice":("+",("+",x,y),y), "acc":("-",("+",x,x),y)}[name]
    def term(tree,i=None,n=0):
        if tree=="xs":
            return "xs" if i is None else ("at","xs",i)
        if tree=="i":
            return "v0"
        op,*xs = tree
        if op in ("left","right","reduce","flipped"):
            kind = "fold" if op in ("reduce","flipped") else "scan"
            x,y = f"s{n}",f"x{n}"
            left = op in ("left","reduce")
            step = ("lambda",(x,y),binary(p,x,y) if left else binary(p,y,x))
            block = (kind,"v0",step,term(xs[0],None,n+1))
            return block if i is None else ("at",block,i)
        if op in ("point","pair"):
            a,*bs = [term(t,None,n+1) for t in xs]
            return unary(q,a) if op=="point" else binary(p,a,bs[0])
        if i is None:
            j = f"j{n}"
            return "tabulate",("length","xs"),("lambda",(j,),term(tree,j,n+1))
        a,*bs = [term(t,i,n+1) for t in xs]
        if op in ("p","q"):
            return unary(p if op=="p" else q,a)
        return binary(p if op=="zip" else op,a,bs[0])
    return term(item["tree"])


def panels(key,item):
    rng = Random(f"{SEED}/{key}/rows")
    issued = {(a if item["initial"] else 0,xs) for a,xs in PROBE}
    p,q = functions(item)
    def make(n,wide=False):
        low,high,r = (8,14,15) if wide else (2,7,6)
        inputs = L["draw"](rng,[rng.randint(low,high) for _ in range(n)],r,item["initial"],issued)
        rows = [((a,xs) if item["initial"] else (xs,),L["evaluate"](item["tree"],p,q,a,xs))
                for a,xs in inputs]
        assert all(abs(x)<2**60 for _,y in rows for x in (y if isinstance(y,tuple) else [y]))
        return rows
    if key.startswith("transfer-"):
        def block(wide):
            return [(":rows",make(32,wide)),(":held-out",make(200,wide))]
        return block(False),block(True)
    if key.startswith("stream-"):
        return ([(":rows",make(32)),(":more-rows",make(64)),(":judging",make(200))],
                [(":held-out",make(200,True))])
    return [(":rows",make(32)),(":judging",make(200))],[]


def emit(writer,out,key,item,panel,challenge=False):
    out.write(f"(:name {key}")
    if not challenge:
        start = "(v0 :int) " if item["initial"] else ""
        ret = ":int" if item["family"]=="scalar" else "(:seq :int)"
        out.write(f" :params ({start}(xs (:seq :int))) :returns {ret}")
    out.write("\n")
    for field,rows in panel:
        writer["write_rows"](out,field,rows)
    out.write(")\n")


def make(kernel,paths,out):
    x5 = runpy.run_path(str(kernel/"gates/make-x5-tasks.py"))
    x6 = runpy.run_path(str(kernel/"gates/make-x6-transfer.py"))
    stats,index = Counter(),{}
    draws = generate(x6,*exclusions(paths,x5,stats),stats)
    out.mkdir(parents=True)
    writer = x5["writer"]
    writer["library_tasks"](out/"catalog.sexp",training_only=True)
    with (out/"retention.sexp").open("x") as extra, (out/"shift.sexp").open("x") as shifted:
        x5["catalog_challenges"](extra,SEED)
        for split,items in draws.items():
            with (out/(split+".sexp")).open("x") as file:
                for i,item in enumerate(items):
                    key = f"{split}-{i:05d}"
                    ordinary,other = panels(key,item)
                    term = as_program(item)
                    index[key] = dict(item,root=term[0],depth=F["depth"](term),expression=F["render"](term))
                    emit(writer,file,key,item,ordinary)
                    if split=="stream":
                        emit(writer,extra,key,item,other,True)
                    elif split=="transfer":
                        pair = f"shift-{i:05d}"
                        index[pair] = index[key]
                        emit(writer,shifted,pair,item,other)
                    stats[split] += 1
    (out/"index.json").write_text(json.dumps(index,sort_keys=True,indent=1)+"\n")
    with (out/"SHA256SUMS").open("x") as file:
        for path in sorted([out/"index.json",*out.glob("*.sexp")]):
            print(sha256(path.read_bytes()).hexdigest(),path.name,sep="  ",file=file)
    print(dict(sorted(stats.items())))


def rebuild(kernel,out):
    # Recover exactly the earlier indices. All task generation is
    # offline. The trainer is given only the anonymous ordinary files.
    with tempfile.TemporaryDirectory() as tmp:
        base = Path(tmp)
        paths = [base/str(seed) for seed in PRIOR]
        F["make"](paths[0],kernel/"gates/make-x5-tasks.py")
        previous = runpy.run_path(str(D/"consequence-data.py"))
        previous["generate"](kernel,paths[0],paths[2],admission=paths[1])
        make(kernel,paths,out)
    assert (out/"SHA256SUMS").read_bytes()==(D/"results/specialized-population/population.txt").read_bytes()


def verify(kernel,out):
    index = json.loads((out/"index.json").read_text())
    for line in (out/"SHA256SUMS").read_text().splitlines():
        sha,name = line.split()
        assert sha256((out/name).read_bytes()).hexdigest()==sha
    for key,v in index.items():
        if key.startswith("shift-"):
            assert index["transfer-"+key[6:]]==v
        assert digest(L["signature"](v["tree"],*functions(v)))==v["signature"]
        assert F["render"](as_program(v))==v["expression"]
    items = [v for key,v in index.items() if not key.startswith("shift-")]
    assert len({v["signature"] for v in items})==len({v["expression"] for v in items})==2256
    for split,n in TOTAL.items():
        rows = [v for key,v in index.items() if key.startswith(split+"-")]
        assert Counter(v["family"] for v in rows)=={k:n//3 for k in FAMILIES}
        if split=="transfer":
            assert Counter((v["family"],v["cost"]) for v in rows)=={
                (k,c):24 for k in FAMILIES for c in (3,4)}
    with tempfile.TemporaryDirectory() as tmp:
        recipes = Path(tmp)/"recipes.sexp"
        recipes.write_text("".join(f'({k} {v["expression"]})\n' for k,v in sorted(index.items())))
        subprocess.run(["sbcl","--dynamic-space-size","6500","--script",D/"functions-check.lisp",
                        str(out.resolve())+"/",recipes,"specialized"],cwd=kernel,check=True)


if __name__=="__main__":
    p = ArgumentParser(description=__doc__)
    p.add_argument("kernel",type=Path,help="v2 directory in a restored tree")
    p.add_argument("out",type=Path)
    group = p.add_mutually_exclusive_group(required=True)
    group.add_argument("--exclude",type=Path,nargs=3,metavar=("FUNCTIONS","ADMISSION","CONSEQUENCE"))
    group.add_argument("--rebuild",action="store_true",help="Also regenerate all earlier exclusion panels")
    group.add_argument("--verify",action="store_true",help="Replay an existing draw in the Lisp kernel")
    opts = p.parse_args()
    if opts.rebuild:
        rebuild(opts.kernel,opts.out)
    elif opts.verify:
        verify(opts.kernel,opts.out)
    else:
        make(opts.kernel,opts.exclude,opts.out)

