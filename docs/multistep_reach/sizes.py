#!/usr/bin/env python3
"""sizes.py A-GLOB B-GLOB ...: against run A, for each run B: verdicts, cells, label reads, and on the
tasks sound in both the cells, the programs that differ and the answers that are larger or smaller."""
import sys, glob, collections
from summ import load
def read(pattern):
    out={}
    for t in load(sorted(glob.glob(pattern))):
        name=t[':name']; out[name if not isinstance(name,tuple) else name[1]]=t
    return out
a=read(sys.argv[1])
def row(tag,d,base):
    c=collections.Counter(t[':verdict'] for t in d.values())
    cells=sum(t[':cells'] for t in d.values()); reads=sum(t.get(':reads',0) for t in d.values())
    both=[k for k in base if k in d and base[k][':verdict']==':sound' and d[k][':verdict']==':sound']
    ca=sum(base[k][':cells'] for k in both); cb=sum(d[k][':cells'] for k in both); rb=sum(d[k].get(':reads',0) for k in both)
    lost=sum(1 for k in base if k in d and base[k][':verdict']==':sound' and d[k][':verdict']!=':sound')
    diff=sum(1 for k in both if base[k][':program']!=d[k][':program'])
    big=sum(1 for k in both if (d[k][':size'] or 0)>(base[k][':size'] or 0)); small=sum(1 for k in both if (d[k][':size'] or 0)<(base[k][':size'] or 0))
    A=sum(t[':cells'] for t in base.values())
    lb=sum(d[k].get(':last',d[k][':cells']) for k in both); lr=sum(d[k].get(':lastreads',d[k].get(':reads',0)) for k in both)
    has=any(':last' in t for t in d.values())
    print(f"{tag:22s} {c[':sound']:4d} {c[':impostor']:3d} {c[':underdetermined']:3d} {c[':unsolved']:4d} | {cells:14,d} {reads:12,d} | {cells/A:6.3f} {(cells+reads)/A:6.3f} | {len(both):4d} {ca:13,d} {cb:13,d} {rb:11,d} {cb/ca if ca else 0:6.3f} {(cb+rb)/ca if ca else 0:6.3f} | lost {lost:2d} other {diff:3d} larger {big:2d} smaller {small:2d}" + (f" | last round {lb/ca:6.3f} {(lb+lr)/ca:6.3f}" if has and ca else ""))
print(f"{'run':22s} {'snd':>4s} {'imp':>3s} {'nd':>3s} {'uns':>4s} | {'cells':>14s} {'label reads':>12s} | {'c/A':>6s} {'+rd/A':>6s} | {'both':>4s} {'A cells':>13s} {'B cells':>13s} {'B reads':>11s} {'ratio':>6s} {'+reads':>6s} |")
for g in sys.argv[1:]:
    row(g.split('/')[-1].split('.')[0], read(g), a)
