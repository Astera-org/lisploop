"""Development coverage with one test or a conjunction of two signed tests."""
from pathlib import Path
from collections import defaultdict,Counter
from itertools import combinations
import runpy
import argparse

support=runpy.run_path(str(Path(__file__).with_name("axis-statistics.py")))


def columns(given):
    colors=sorted(set.intersection(*({a for row in x for a in row} for x,_ in given)))
    out=defaultdict(list)
    target=[]
    for x,y in given:
        trans=list(zip(*x))
        for i,(row,vals) in enumerate(zip(x,y)):
            for j,(v,w) in enumerate(zip(row,vals)):
                out["center"].append(v)
                target.append(w)
                for k,p,seq in [("a",i,trans[j]),("b",j,row)]:
                    out[k,"pos"].append(p)
                    out[k,"size"].append(len(seq))
                    for label in [None]+colors:
                        b=v if label is None else label
                        for invert in (False,True):
                            ids=[z for z,t in enumerate(seq) if (t==b)!=invert]
                            out[k,"count",label,invert].append(len(ids))
                            out[k,"first",label,invert].append(ids[0] if ids else len(seq))
                            out[k,"last",label,invert].append(ids[-1] if ids else -1)
                            out[k,"before",label,invert].append(sum(z<p for z in ids))
                            out[k,"after",label,invert].append(sum(z>p for z in ids))
                    if p:
                        out[k,"previous"].append(seq[p-1])
                    else:
                        out[k,"previous"].append(v)
                    out[k,"next"].append(seq[p+1] if p+1<len(seq) else v)
                    out[k,"low"].append(min(seq))
                    out[k,"high"].append(max(seq))
    return target,out,colors


def cases(given,pairs,minimum=0):
    target,cols,colors=columns(given)
    center=cols["center"]
    literals=sorted(set(target)|set(center)|{0,1})
    def mask(col):
        return int.from_bytes(bytes(col),"little")
    full=mask([1]*len(target))
    def arrays(k):
        return (k for _ in center) if isinstance(k,int) else cols[k]
    def same(k):
        return mask(a==b for a,b in zip(target,arrays(k)))
    leaves=["center"]+literals
    matches={k:same(k) for k in leaves}
    if full in matches.values():
        yield "direct"
        return
    def test(keys,arms):
        def cuts():
            for x in keys:
                for y in literals:
                    for op in ("=","<",">"):
                        yield x,y,op
            for x,y in combinations(keys,2):
                for op in ("=","<",">"):
                    yield x,y,op
        seen={}
        retained={pair:set() for pair in arms}
        for x,y,op in cuts():
            if op=="=":
                g=mask(a==b for a,b in zip(arrays(x),arrays(y)))
            elif op=="<":
                g=mask(a<b for a,b in zip(arrays(x),arrays(y)))
            else:
                g=mask(a>b for a,b in zip(arrays(x),arrays(y)))
            if g not in seen:
                seen[g]=True
                for z,o in arms:
                    for m in (g,full^g):
                        if m&o==o:
                            if not pairs:
                                if not m&z:
                                    return True
                                continue
                            old=retained[z,o]
                            bad=m&z
                            if not bad or any(not (bad&prior) for prior in old):
                                return True
                            old.add(bad)
        return False
    # A branch counts once per example in which some cell requires it.
    examples=[]
    offset=0
    for _,y in given:
        n=sum(map(len,y))
        examples.append(((1<<(8*n))-1)<<(8*offset))
        offset+=n
    assert offset==len(target)
    def enough(side):
        return not minimum or sum(bool(side&example) for example in examples)>=minimum
    exprs=set()
    for k,yes in matches.items():
        for l,no in matches.items():
            if (yes|no)==full and enough(full^yes) and enough(full^no):
                exprs.add((full^yes,full^no))
    if exprs:
        yield "two-arms"
        for label,types in (
            ("pos",set()),("count",{"count"}),("limits",{"first","last"}),
            ("rank",{"before","after"}),("neighbours",{"previous","next"}),
            ("extrema",{"low","high"}),("joint",{"count","first","last","before","after"})):
            if label=='joint' and not pairs:
                continue
            solo=["center"]+[k for k in cols if isinstance(k,tuple) and k[1] in types|{"size","pos"}]
            if test(solo,exprs):
                yield label


def main(folder,pairs,minimum=0):
    counts=Counter()
    unique=Counter()
    for _,given in support["examples"](folder):
        group=set(cases(given,pairs,minimum))
        counts.update(group)
        if group-{"two-arms","direct"}:
            unique.update([",".join(sorted(group-{"two-arms"}))])
    for key in sorted(counts):
        print(key,counts[key],sep="\t")
    for key in sorted(unique):
        print("partition/"+key,unique[key],sep="\t")


if __name__=="__main__":
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument("folder",type=Path)
    cli.add_argument("--pairs",action="store_true")
    cli.add_argument("--minimum",type=int,choices=(0,1,2),default=0)
    opts=cli.parse_args()
    main(opts.folder,opts.pairs,opts.minimum)
