#!/usr/bin/env python3
"""wtab.py [ARM:NAME ...]: markdown tables for the word-chooser runs runs/w{x4,deep,dc,lf}-ARM.*.out.
The baseline of every figure is the leaf route (ARM leaf); the control of the last-round figures is
the rounds with types only (ARM types)."""
import sys, glob, collections
from summ import load
SETS=[('x4','X4 held-out'),('deep','Deep'),('dc','DreamCoder'),('lf','LF250')]
import os
if os.environ.get('WSETS'): SETS=[tuple(x.split(':',1)) for x in os.environ['WSETS'].split(';')]
log=os.environ.get('WLOG','batch_w.log')
if os.path.exists(log):
    done=open(log).read()
    SETS=[(p,n) for p,n in SETS if f'batch {p} done' in done]
def read(pattern):
    out={}
    for t in load(sorted(glob.glob(pattern))):
        name=t[':name']; out[name if not isinstance(name,tuple) else name[1]]=t
    return out
arms=[a.split(':',1) for a in sys.argv[1:]] or [['arm6','Arm 6'],['types','Rounds, types only'],['handj','Rounds, hand words'],['learnedj','Rounds, kernel-scored words']]
# WDIR: where the runs are, as launch_ida.sh writes them (w{set}-{arm}.{shard}.out) or as run.sh does (w{set}-{arm}.txt)
WDIR=os.environ.get('WDIR','runs')
def runs(p,arm): return read(f"{WDIR}/w{p}-{arm}.[0-9]*.out") or read(f"{WDIR}/w{p}-{arm}.txt")
data={p:{arm:runs(p,arm) for arm in ['leaf','types']+[a for a,_ in arms]} for p,_ in SETS}
def stats(p,arm):
    base=data[p]['leaf']; d=data[p][arm]
    if not d or len(d)!=len(base): return None
    c=collections.Counter(t[':verdict'] for t in d.values())
    A=sum(t[':cells'] for t in base.values()); cells=sum(t[':cells'] for t in d.values()); reads=sum(t.get(':reads',0) for t in d.values())
    both=[k for k in base if base[k][':verdict']==':sound' and d[k][':verdict']==':sound']
    ca=sum(base[k][':cells'] for k in both); cb=sum(d[k][':cells'] for k in both); rb=sum(d[k].get(':reads',0) for k in both)
    lb=sum(d[k].get(':last',d[k][':cells']) for k in both); lr=sum(d[k].get(':lastreads',d[k].get(':reads',0)) for k in both)
    has=lambda t: isinstance(t[':size'],int)
    pb=[k for k in base if has(base[k]) and has(d[k])]
    diff=sum(1 for k in pb if base[k][':program']!=d[k][':program']); big=sum(1 for k in pb if d[k][':size']>base[k][':size'])
    rounds=sum(d[k].get(':rounds',1) for k in both)
    return dict(sound=c[':sound'],imp=c[':impostor'],nd=c[':underdetermined'],uns=c[':unsolved'],whole=(cells+reads)/A,both=(cb+rb)/ca,
                last=(lb+lr)/ca,readshare=rb/ca,n=len(both),diff=diff,pb=len(pb),big=big,cells=A,rounds=rounds)
def row(name,f): print(f"| {name} | "+" | ".join(f(p) for p,_ in SETS)+" |")
def head(first): print(f"| {first} | "+" | ".join(n for _,n in SETS)+" |"); print("|:--|"+"--:|"*len(SETS))
def cell(p,arm,fmt):
    s=stats(p,arm); return fmt(s) if s else ""
head("Cells and label reads over the leaf route, tasks sound in both")
row("Leaf route: sound / impostors / not determined / unsolved", lambda p: "{sound} / {imp} / {nd} / {uns}".format(**stats(p,'leaf')))
row("Leaf route: cells", lambda p: f"{stats(p,'leaf')['cells']:,}")
for arm,name in arms: row(name, lambda p: cell(p,arm,lambda s: f"{s['both']:.3f}"))
print(); head("Last round alone, over the last round of the control")
row("Control: rounds, types only (over the leaf route)", lambda p: cell(p,'types',lambda s: f"{s['last']:.3f}"))
for arm,name in arms:
    if arm in ('arm6','types'): continue
    def f(p):
        s=stats(p,arm); c=stats(p,'types')
        if not s or not c: return ""
        # on the tasks sound in the leaf route, the control and the arm
        base=data[p]['leaf']; d=data[p][arm]; t=data[p]['types']
        keys=[k for k in base if base[k][':verdict']==d[k][':verdict']==t[k][':verdict']==':sound']
        num=sum(d[k][':last']+d[k][':lastreads'] for k in keys); den=sum(t[k][':last']+t[k][':lastreads'] for k in keys)
        return f"{num/den:.3f}"
    row(name,f)
print(); head("Whole set: sound / impostors, cells and reads over the leaf route")
row("Leaf route", lambda p: cell(p,'leaf',lambda s: f"{s['sound']} / {s['imp']}, 1.000"))
for arm,name in arms: row(name, lambda p: cell(p,arm,lambda s: f"{s['sound']} / {s['imp']}, {s['whole']:.3f}"))
print(); head("Programs that differ from the leaf route's, and how many are larger")
for arm,name in arms: row(name, lambda p: cell(p,arm,lambda s: f"{s['diff']} of {s['pb']}, {s['big']} larger"))
print(); head("Label reads as a share of the leaf route's cells, tasks sound in both")
for arm,name in arms:
    if arm in ('arm6','types'): continue
    row(name, lambda p: cell(p,arm,lambda s: f"{s['readshare']:.3f}"))
