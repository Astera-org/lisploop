"""Descriptive tests on demonstration pairs only, in the old development split."""
from collections import Counter
from hashlib import sha256
from itertools import combinations, product
from pathlib import Path
import argparse
import json


def shape(x):
    return len(x),len(x[0])


def functional(pairs):
    seen={}
    for x,y in pairs:
        if seen.setdefault(x,y)!=y:
            return False
    return True


def region(x, predicate, hull):
    coords=[(r,c) for r,row in enumerate(x) for c,v in enumerate(row) if predicate(v)]
    if not coords:
        return ()
    def indices(level):
        group=sorted({pos[level] for pos in coords})
        return range(group[0],group[-1]+1) if hull else group
    return tuple(tuple(x[i][j] for j in indices(1)) for i in indices(0))


def possible(x):
    table=Counter(v for row in x for v in row)
    tested={}
    for v in table:
        tested["value",v]=lambda t,v=v:t==v
    for ranking,k in [("largest",max(table.values())),("smallest",min(table.values()))]:
        tested[ranking]=lambda v,k=k:table[v]==k
    for r in (0,-1):
        for c in (0,-1):
            tested["corner",r,c]=lambda v,r=r,c=c:v==x[r][c]
    return {(label,invert,hull):region(x,lambda t:f(t)!=invert,hull)
            for label,f in tested.items() for invert,hull in product((False,True),repeat=2)}


def crops(examples):
    rows=[(possible(x),y) for x,y in examples]
    keys=set.intersection(*(set(options) for options,_ in rows))
    same={key for key in keys if all(len(opts[key]) and shape(opts[key])==shape(y) for opts,y in rows)}
    exact={key for key in same if all(opts[key]==y for opts,y in rows)}
    return same,exact


def profile(samples):
    local=[]
    for x,y in samples:
        n,m=shape(x)
        cnt=Counter(v for row in x for v in row)
        for i,row in enumerate(x):
            for j,a in enumerate(row):
                reads=tuple(x[i+r][j+c] if 0<=i+r<n and 0<=j+c<m else None
                            for r,c in product(range(-1,2),repeat=2))
                freq=(cnt[a],row.count(a),sum(r[j]==a for r in x))
                local.append((reads,freq,y[i][j]))
    def at(indices):
        return functional((tuple(v[k] for k in indices),wanted) for v,_,wanted in local)
    def width():
        for size in range(1,4):
            if any(at(comb) for comb in combinations(range(9),size)):
                return str(size)
        return "4+" if at(range(9)) else "insufficient"
    return width(),functional((v[4],w) for v,_,w in local),functional(
        ((v[4],freq),w) for v,freq,w in local)


def features(examples):
    same=all(shape(x)==shape(y) for x,y in examples)
    shape_only=functional((shape(x),shape(y)) for x,y in examples)
    shrink=all(all(a>=b for a,b in zip(shape(x),shape(y))) for x,y in examples)
    yield "all"
    if same:
        yield "same"
        n,point,counts=profile(examples)
        yield "neighborhood/"+n
        if point:
            yield "symbol"
        elif counts:
            yield "extra-counts"
    else:
        yield "changed"
        if not shape_only:
            yield "shape-conflict"
        if shrink:
            yield "subshape"
            options,exact=crops(examples)
            if options:
                yield "matching-dimensions"
            if exact:
                yield "exact-region"
                if not shape_only:
                    yield "exact-after-conflict"
                if any(not hull for _,_,hull in exact):
                    yield "region-projections"
                if any(hull for _,_,hull in exact):
                    yield "region-intervals"


def main(folder):
    data=sorted(folder.glob("*.json"),key=lambda x:sha256(x.name.encode()).digest())
    assert len(data)==400
    # Match the old order and verify content against the original release.
    root=Path(__file__).parent/"results"/"arc-confirm"/"arcHoldout-factor-coupled-rect-develop"
    digests=json.loads((root/"manifest.json").read_text())["source"]
    counts=Counter()
    for path in data[:200]:
        assert sha256(path.read_bytes()).hexdigest()==digests[path.name]
        pairs=json.loads(path.read_text())["train"]
        def cells(x):
            return tuple(map(tuple,x))
        counts.update(features([(cells(t["input"]),cells(t["output"])) for t in pairs]))
    for key in sorted(counts):
        print(key,counts[key],sep="\t")


if __name__=="__main__":
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument("folder",type=Path)
    main(cli.parse_args().folder)
