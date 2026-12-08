#!/usr/bin/env python3
"""ledger.py GLOB ...: the kernel's own ledger summed over a run (cells by kind of work)."""
import sys, glob, re, collections
for g in sys.argv[1:]:
    tot=collections.Counter(); cells=0
    for f in sorted(glob.glob(g)):
        for line in open(f):
            m=re.search(r":cells (\d+)",line); cells+=int(m.group(1)) if m else 0
            led=re.search(r":ledger \((.*?)\)\) :program",line)
            if led:
                for k,v in re.findall(r"\((:[a-z-]+) \. (\d+)\)",led.group(1)+")"): tot[k]+=int(v)
    top=", ".join(f"{k[1:]} {v/cells:.1%}" for k,v in tot.most_common(7))
    print(f"{g.split('/')[-1].split('.')[0]:16s} cells {cells:14,d}; label {tot[':label']:12,d} ({tot[':label']/cells:.1%}); {top}")
