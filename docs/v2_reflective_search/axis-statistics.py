"""Which observations determine the value? Descriptive, development only."""
from pathlib import Path
from collections import Counter, defaultdict
from itertools import combinations
from hashlib import sha256
import argparse
import json


def examples(folder):
    order=sorted(folder.glob("*.json"),key=lambda p:sha256(p.name.encode()).digest())
    assert len(order)==400
    root=Path(__file__).parent/"results"/"arc-confirm"/"arcHoldout-factor-coupled-rect-develop"
    digests=json.loads((root/"manifest.json").read_text())["source"]
    for i,path in enumerate(order[:200]):
        assert sha256(path.read_bytes()).hexdigest()==digests[path.name]
        given=json.loads(path.read_text())["train"]
        def shape(x):
            return len(x),len(x[0])
        if all(shape(q["input"])==shape(q["output"]) for q in given):
            yield i,[(q["input"],q["output"]) for q in given]


def data(given):
    colors=set.intersection(*({a for row in x for a in row} for x,_ in given))
    values,seqs=[],defaultdict(list)
    for x,y in given:
        whole=Counter(a for row in x for a in row)
        cols=list(map(Counter,zip(*x)))
        for row,dest in zip(x,y):
            local=Counter(row)
            for a,b,other in zip(row,dest,cols):
                values.append(b)
                seqs["center"].append(a)
                for k,counts in [("row",local),("column",other),("whole",whole)]:
                    seqs[k,"count"].append(counts[a])
                    seqs[k,"different"].append(len(counts))
                    for color in colors:
                        seqs[k,"literal",color].append(counts[color])
                    for f in (min,max):
                        seqs[k,f.__name__].append(f(counts))
    return values,seqs


def support(target,cols):
    seen={}
    for v,val in zip(zip(*cols),target):
        if seen.setdefault(v,val)!=val:
            return False
    return True


def conditional(target,readings):
    # Can one test on these observations suffice? Both arms are a
    # reading or a literal. Only observed values and 0,1 as literals.
    cols=sorted(set(map(tuple,readings)))
    constants={0,1}|set(target)|{v for col in cols for v in col}
    def mask(xs):
        return int.from_bytes(bytes(xs),"little")
    full=mask([1]*len(target))
    def guard(a,b,lit):
        if lit:
            yield mask(v==b for v in a)
            yield mask(v<b for v in a)
            yield mask(v>b for v in a)
        else:
            yield mask(v==w for v,w in zip(a,b))
            yield mask(v<w for v,w in zip(a,b))
            yield mask(v>w for v,w in zip(a,b))
    fits=set()
    for col in cols:
        fits.add(mask(v==w for v,w in zip(col,target)))
    fits.update(mask(v==b for v in target) for b in set(target))
    if full in fits:
        return True
    feasible=[(full^a,full^b) for a in fits for b in fits if full==a|b]
    if feasible:
        for i,a in enumerate(cols):
            for b in cols[:i]+list(constants):
                for g in guard(a,b,isinstance(b,int)):
                    if any((g&zero)==0 and (g&one)==one for zero,one in feasible):
                        return True
    return False


def evaluate(y,seqs):
    center=seqs["center"]
    yield "all"
    if support(y,[center]):
        yield "center"
        return
    yield "conflict"
    for title,allowed in [
        ("current",{"count"}),
        ("queries",{"count","literal"}),
        ("extreme",{"count","literal","min","max"}),
        ("all-stats",{"count","literal","min","max","different"})]:
        cols=[c for key,c in seqs.items() if key=="center" or key[1] in allowed]
        if support(y,cols):
            yield title
            if any(support(y,[center,c]) for c in cols):
                yield title+"/center+one"
            if any(support(y,pair) for pair in combinations(cols,2)):
                yield title+"/two"
            if conditional(y,cols):
                yield title+"/if"


def main(path):
    counts=Counter()
    for _,given in examples(path):
        counts.update(evaluate(*data(given)))
    for key in sorted(counts):
        print(key,counts[key],sep="\t")


if __name__=="__main__":
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument("folder",type=Path)
    main(cli.parse_args().folder)
