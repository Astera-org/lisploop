#!/usr/bin/env python3
"""verdicts.py A-GLOB B-GLOB: the tasks whose verdict differs between two runs, and the totals."""
import sys, glob, collections
from summ import load
def read(pattern):
    out={}
    for t in load(sorted(glob.glob(pattern))):
        name=t[':name']; out[name if not isinstance(name,tuple) else name[1]]=t
    return out
a=read(sys.argv[1]); b=read(sys.argv[2])
def tot(d):
    c=collections.Counter(t[':verdict'] for t in d.values())
    return f"{len(d)} tasks, sound {c[':sound']}, impostors {c[':impostor']}, not determined {c[':underdetermined']}, unsolved {c[':unsolved']}; cells {sum(t[':cells'] for t in d.values()):,}" + (f"; label reads {sum(t.get(':reads',0) for t in d.values()):,}" if any(':reads' in t for t in d.values()) else "")
print("A:",tot(a)); print("B:",tot(b))
moves=collections.Counter(); lost=[]
for k in a:
    if k in b and a[k][':verdict']!=b[k][':verdict']:
        moves[(a[k][':verdict'],b[k][':verdict'])]+=1
        if a[k][':verdict']==':sound': lost.append(k)
print("moves:",dict(moves)); print("sound in A and not in B:",lost[:12])
both=[k for k in a if k in b and a[k][':verdict']==':sound' and b[k][':verdict']==':sound']
print(f"on the {len(both)} tasks sound in both: cells A {sum(a[k][':cells'] for k in both):,}, B {sum(b[k][':cells'] for k in both):,}"
      + (f", B label reads {sum(b[k].get(':reads',0) for k in both):,}" if any(':reads' in b[k] for k in both) else ""))
same=sum(1 for k in both if a[k][':program']==b[k][':program'])
print(f"same program on {same} of them")
