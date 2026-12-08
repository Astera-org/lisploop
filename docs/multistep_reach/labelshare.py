#!/usr/bin/env python3
"""labelshare.py A-GLOB B-GLOB: on the tasks sound in both runs: cells of A, cells of B, and how much of
B's cells the kernel's ledger books as label work."""
import sys, glob, re
def read(pattern):
    out={}
    for f in sorted(glob.glob(pattern)):
        for line in open(f):
            name=re.search(r":name (\S+)",line).group(1); v=re.search(r":verdict (\S+)",line).group(1)
            cells=int(re.search(r":cells (\d+)",line).group(1)); m=re.search(r"\(:label \. (\d+)\)",line)
            out[name]=(v,cells,int(m.group(1)) if m else 0)
    return out
a=read(sys.argv[1]); b=read(sys.argv[2])
both=[k for k in a if k in b and a[k][0]==':sound' and b[k][0]==':sound']
ca=sum(a[k][1] for k in both); cb=sum(b[k][1] for k in both); lb=sum(b[k][2] for k in both)
print(f"{sys.argv[2].split('/')[-1].split('.')[0]:14s} sound in both {len(both):3d}: A {ca:13,d}  B {cb:13,d} ({cb/ca:.3f})  of which label work {lb:11,d} ({lb/ca:.3f} of A); B without it {(cb-lb)/ca:.3f}")
