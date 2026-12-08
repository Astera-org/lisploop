#!/usr/bin/env python3
"""tab.py PREFIX:NAME ...: markdown rows for the leaf-route tables. For each dataset the runs are
runs/PREFIX-ARM.*.out (or, for X4 under the strict rule, the ix4-/jx4- names)."""
import sys, glob, collections
from summ import load
def read(pattern):
    out={}
    for t in load(sorted(glob.glob(pattern))):
        name=t[':name']; out[name if not isinstance(name,tuple) else name[1]]=t
    return out
ARMS=[('leaf','Leaf route'),('arm6p3','Arm 6, cheap probes'),('types','Rounds, types only'),('hand','Rounds, hand, per word'),('handj1','Rounds, handj, one step only'),('handj','Rounds, handj, any horizon'),('learnedj','Rounds, learnedj, any horizon'),('handj-a6','Rounds, handj and arm 6')]
def path(prefix,arm):
    if prefix=='ix4': return f"runs/{'ix4' if arm in ('leaf','arm6p3') else 'jx4'}-{arm}.[0-9]*.out"
    return f"runs/{prefix}-{arm}.[0-9]*.out"
sets=[a.split(':') for a in sys.argv[1:]]
data={p:{arm:read(path(p,arm)) for arm,_ in ARMS} for p,_ in sets}
def stats(p,arm):
    base=data[p]['leaf']; d=data[p][arm]
    if not d: return None
    c=collections.Counter(t[':verdict'] for t in d.values())
    A=sum(t[':cells'] for t in base.values()); cells=sum(t[':cells'] for t in d.values()); reads=sum(t.get(':reads',0) for t in d.values())
    both=[k for k in base if k in d and base[k][':verdict']==':sound' and d[k][':verdict']==':sound']
    ca=sum(base[k][':cells'] for k in both); cb=sum(d[k][':cells'] for k in both); rb=sum(d[k].get(':reads',0) for k in both)
    lb=sum(d[k].get(':last',d[k][':cells']) for k in both); lr=sum(d[k].get(':lastreads',d[k].get(':reads',0)) for k in both)
    has=lambda t: isinstance(t[':size'],int)
    pb=[k for k in base if k in d and has(base[k]) and has(d[k])]
    diff=sum(1 for k in pb if base[k][':program']!=d[k][':program']); big=sum(1 for k in pb if d[k][':size']>base[k][':size'])
    mv=collections.Counter((base[k][':verdict'][1:4],d[k][':verdict'][1:4]) for k in base if k in d and base[k][':verdict']!=d[k][':verdict'])
    return dict(sound=c[':sound'],imp=c[':impostor'],nd=c[':underdetermined'],uns=c[':unsolved'],whole=(cells+reads)/A,both=(cb+rb)/ca,last=(lb+lr)/ca,n=len(both),diff=diff,pb=len(pb),big=big,toimp=mv[('und','imp')]+mv[('sou','imp')],cells=A)
print("| Arm | "+" | ".join(n for _,n in sets)+" |"); print("|:--|"+"--:|"*len(sets))
print("| Leaf route: sound / impostors / not determined / unsolved | "+" | ".join("{sound} / {imp} / {nd} / {uns}".format(**stats(p,'leaf')) for p,_ in sets)+" |")
print("| Leaf route: cells | "+" | ".join(f"{stats(p,'leaf')['cells']:,}" for p,_ in sets)+" |")
for arm,name in ARMS[1:]:
    print(f"| {name} | "+" | ".join((lambda s: f"{s['both']:.3f}" if s else "")(stats(p,arm)) for p,_ in sets)+" |")
for arm,name in ARMS[2:]:
    print(f"| Last round: {name[8:]} | "+" | ".join((lambda s: f"{s['last']:.3f}" if s else "")(stats(p,arm)) for p,_ in sets)+" |")
print()
print("| Arm | "+" | ".join(n for _,n in sets)+" |"); print("|:--|"+":--|"*len(sets))
for arm,name in ARMS:
    print(f"| {name} | "+" | ".join((lambda s: f"{s['sound']} / {s['imp']}, {s['whole']:.3f}" if s else "")(stats(p,arm)) for p,_ in sets)+" |")
print()
print("| Arm | "+" | ".join(n for _,n in sets)+" |"); print("|:--|"+":--|"*len(sets))
for arm,name in ARMS[1:]:
    print(f"| {name} | "+" | ".join((lambda s: f"{s['diff']} of {s['pb']}, {s['big']} larger, {s['toimp']} to impostor" if s else "")(stats(p,arm)) for p,_ in sets)+" |")
