#!/usr/bin/env python3
"""moves.py A-GLOB B-GLOB ...: over every task with a program in A and in B: programs that differ,
answers larger or smaller; and the verdicts that moved."""
import sys,glob,collections
from summ import load
def read(pattern):
    out={}
    for t in load(sorted(glob.glob(pattern))):
        name=t[':name']; out[name if not isinstance(name,tuple) else name[1]]=t
    return out
a=read(sys.argv[1])
has=lambda t: isinstance(t[':size'],int)
for g in sys.argv[2:]:
    b=read(g)
    both=[k for k in a if k in b and has(a[k]) and has(b[k])]
    big=[k for k in both if b[k][':size']>a[k][':size']]; small=[k for k in both if b[k][':size']<a[k][':size']]
    diff=[k for k in both if b[k][':program']!=a[k][':program']]
    mv=collections.Counter((a[k][':verdict'][1:4],b[k][':verdict'][1:4]) for k in a if k in b and a[k][':verdict']!=b[k][':verdict'])
    print(f"{g.split('/')[-1].split('.')[0]:14s} programs in both {len(both)}: differ {len(diff)}, larger {len(big)}, smaller {len(small)}; moves "+", ".join(f"{x}->{y} {n}" for (x,y),n in sorted(mv.items())))
