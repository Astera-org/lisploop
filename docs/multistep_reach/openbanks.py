#!/usr/bin/env python3
"""openbanks.py FILE...: the enumeration of the banks, by the problems they serve."""
import sys, collections, re
from summ import load, plist
tasks=load(sys.argv[1:])
by=collections.Counter(); tot=0; cells=0
for t in tasks:
    cells+=t[':cells']
    for b in (t[':banks'] if t[':banks']!='nil' else []):
        b=plist(b)
        labels=b.get(':labels','nil')
        names=sorted(set(re.sub(r'\d+','N',(l[1] if isinstance(l,tuple) else str(l)).split(',')[0]) for l in (labels if labels!='nil' else [])))
        kind='open' if (b[':kept']=='nil' or not b[':kept']) else 'target'
        by[(kind,' + '.join(names))]+=b[':enum']; tot+=b[':enum']
print(f"{len(tasks)} tasks, {cells:,} cells, enumeration {tot:,}")
for (kind,names),v in by.most_common(14):
    print(f"  {kind:6s} {v:15,d} {v/cells:6.1%}  {names[:110]}")
