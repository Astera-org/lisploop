#!/usr/bin/env python3
"""bydepth.py PREFIX A B ...: the deep battery by depth: for each arm sound count, cells (and with label
reads) over the cells of arm A, and the last round over A on the tasks sound in both."""
import sys, glob, collections
from summ import load
def read(pattern):
    out={}
    for t in load(sorted(glob.glob(pattern))):
        name=t[':name']; out[name if not isinstance(name,tuple) else name[1]]=t
    return out
pre=sys.argv[1]; arms=sys.argv[2:]
runs={a:read(f"{pre}{a}.[0-9]*.out") for a in arms}
base=runs[arms[0]]
for depth in sorted({k.split('-')[0] for k in base}):
    keys=[k for k in base if k.startswith(depth+'-')]
    print(f"{depth}: {len(keys)} tasks")
    for a in arms:
        d=runs[a]; ks=[k for k in keys if k in d]
        c=collections.Counter(d[k][':verdict'] for k in ks)
        cells=sum(d[k][':cells'] for k in ks); reads=sum(d[k].get(':reads',0) for k in ks); A=sum(base[k][':cells'] for k in ks)
        both=[k for k in ks if base[k][':verdict']==':sound' and d[k][':verdict']==':sound']
        ca=sum(base[k][':cells'] for k in both); cb=sum(d[k][':cells'] for k in both); rb=sum(d[k].get(':reads',0) for k in both)
        lb=sum(d[k].get(':last',d[k][':cells']) for k in both); lr=sum(d[k].get(':lastreads',d[k].get(':reads',0)) for k in both)
        lost=sum(1 for k in ks if base[k][':verdict']==':sound' and d[k][':verdict']!=':sound')
        print(f"   {a:10s} sound {c[':sound']:3d} imp {c[':impostor']:2d} nd {c[':underdetermined']:2d} uns {c[':unsolved']:3d} | cells {cells:14,d} {cells/A:6.3f} +reads {(cells+reads)/A:6.3f} | both {len(both):3d}: {cb/ca if ca else 0:6.3f} +reads {(cb+rb)/ca if ca else 0:6.3f}; last round {lb/ca if ca else 0:6.3f} +reads {(lb+lr)/ca if ca else 0:6.3f} | lost {lost}")
