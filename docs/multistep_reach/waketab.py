#!/usr/bin/env python3
"""waketab.py [DIR]: the tables of the wake-up store against the leaf route and the rounds, from
runs named SET-ARM.txt in DIR, as run.sh writes them (or SET-ARM.SHARD.out). Markdown.

Arms: leaf, arm6, r-NAME (rounds), c-NAME (the wake-up store), n-NAME (the store without the
comparisons of its catch-ups); NAME is none, types, handj, kl0, klb or learnedj."""
import sys, glob, os, collections, statistics
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from summ import load, shards
DIR=sys.argv[1] if len(sys.argv)>1 else 'runs'
SETS=[('x4','X4 held-out'),('deep','Deep'),('dc','DreamCoder'),('lf','LF250')]
if os.environ.get('WSETS'): SETS=[tuple(x.split(':',1)) for x in os.environ['WSETS'].split(';')]
WORDS=[('types','types only'),('handj','hand words'),('kl0','chosen words'),('klb','chosen words, second seed'),('learnedj','kernel-scored words')]
NAMES='reads judged slept woken caught caught-cells shrunk shrunk-awake pauses mid-level off audit-missing compared taken'.split()
def read(p,arm):
    files=shards(f"{DIR}/{p}-{arm}.[0-9]*.out") or glob.glob(f"{DIR}/{p}-{arm}.txt")
    return {t[':name']:t for t in load(files)}
ALL=['leaf','arm6','c-none']+[f'{k}-{w}' for k in 'rcn' for w,_ in WORDS]
data={p:{arm:read(p,arm) for arm in ALL} for p,_ in SETS}
def ok(p,arm): return bool(data[p][arm]) and len(data[p][arm])==len(data[p]['leaf'])
def work(t): return t[':cells']+t.get(':reads',0)
def last(t): return t[':last']+t[':lastreads']
def sound(t): return t[':verdict']==':sound'
def counts(d):
    c=collections.Counter(t[':verdict'] for t in d.values()); return c[':sound'],c[':impostor'],c[':underdetermined'],c[':unsolved']
def head(first): print(f"\n| {first} | "+" | ".join(n for _,n in SETS)+" |"); print("|:--|"+"--:|"*len(SETS))
def row(name,f,arm=None):
    if arm is None or any(ok(p,a) for p,_ in SETS for a in ([arm] if isinstance(arm,str) else arm)):
        print(f"| {name} | "+" | ".join(f(p) for p,_ in SETS)+" |")
def both(p,*arms):
    base=data[p]['leaf']; return [k for k in base if sound(base[k]) and all(sound(data[p][a][k]) for a in arms)]
def ratio(p,arm,f=work,ks=None):
    if not ok(p,arm): return ""
    ks=both(p,arm) if ks is None else ks
    return "%.3f"%(sum(f(data[p][arm][k]) for k in ks)/sum(data[p]['leaf'][k][':cells'] for k in ks))

head("Control")
row("Leaf route: sound / impostors / not determined / unsolved", lambda p: "%d / %d / %d / %d"%counts(data[p]['leaf']))
row("Leaf route: cells", lambda p: f"{sum(t[':cells'] for t in data[p]['leaf'].values()):,}")
def same(p):
    if not ok(p,'c-none'): return ""
    a=data[p]['leaf']; b=data[p]['c-none']
    n=sum(1 for k in a if (a[k][':verdict'],a[k][':cells'],a[k][':program'])!=(b[k][':verdict'],b[k][':cells'],b[k][':program']))
    return "every task the same" if n==0 else f"{n} tasks differ"
row("The wrappers of the store with no bank filtered", same)

head("Cells and label reads over the leaf route's cells, tasks sound in both")
row("Arm 6 (one step, in the kernel)", lambda p: ratio(p,'arm6'), 'arm6')
for w,name in WORDS:
    row(f"Rounds, {name}: every round", lambda p: ratio(p,'r-'+w), 'r-'+w)
    row(f"Rounds, {name}: the last round alone", lambda p: ratio(p,'r-'+w,last), 'r-'+w)
    row(f"Wake-up store, {name}, catch-ups that only store", lambda p: ratio(p,'n-'+w), 'n-'+w)
    row(f"**Wake-up store, {name}**", lambda p: ("**%s**"%ratio(p,'c-'+w)) if ok(p,'c-'+w) else "", 'c-'+w)

head("The test: the store over the last round, on the tasks sound in the leaf route, the rounds and the store")
for w,name in WORDS:
    def f(p):
        r,c='r-'+w,'c-'+w
        if not (ok(p,r) and ok(p,c)): return ""
        ks=both(p,r,c); L=sum(data[p]['leaf'][k][':cells'] for k in ks)
        a=sum(work(data[p][c][k]) for k in ks); b=sum(last(data[p][r][k]) for k in ks); e=sum(work(data[p][r][k]) for k in ks)
        return "%.3f (%.3f; last round %.3f, every round %.3f; %d tasks)"%(a/b,a/L,b/L,e/L,len(ks))
    row(name[0].upper()+name[1:],f,['c-'+w])

head("The same without the three largest tasks of the leaf route; and the median task's store over last round")
for w,name in WORDS:
    def f(p):
        r,c='r-'+w,'c-'+w
        if not (ok(p,r) and ok(p,c)): return ""
        ks=sorted(both(p,r,c),key=lambda k:-data[p]['leaf'][k][':cells'])
        k3=ks[3:]
        return "%.3f; %.3f"%(sum(work(data[p][c][k]) for k in k3)/sum(last(data[p][r][k]) for k in k3),
                             statistics.median(work(data[p][c][k])/last(data[p][r][k]) for k in ks))
    row(name[0].upper()+name[1:],f,['c-'+w])

def groups(p,r,c):
    """The tasks sound in the leaf route, the rounds R and the store C, by what the rounds did:
    plain (the answer has the size of the last round's bound), late (the rounds went past the
    size of their answer: the bound was too large for a class it takes), composed (the answer is
    larger than the bound of its round: put together from parts)."""
    ks=both(p,r,c); R=data[p][r]
    bound=lambda k: R[k][':rounds']+1              # the bound of the last round; the first round has 2
    size=lambda k: max(2,R[k][':size'])
    late=[k for k in ks if bound(k)>size(k)]
    comp=[k for k in ks if bound(k)<size(k)]
    plain=[k for k in ks if bound(k)==size(k)]
    return plain,late,comp
head("The same by kind of task: tasks; the store over the last round; the last round and the store over the leaf route")
for w,name in WORDS:
    r,c='r-'+w,'c-'+w
    for i,kind in enumerate(["answer of the size of the last round's bound","the rounds went past the size of their answer","answer larger than the bound of its round (composed)"]):
        def f(p):
            if not (ok(p,r) and ok(p,c)): return ""
            g=groups(p,r,c)[i]
            if not g: return "0"
            L=sum(data[p]['leaf'][k][':cells'] for k in g); a=sum(work(data[p][c][k]) for k in g); b=sum(last(data[p][r][k]) for k in g)
            return "%d; %.3f; %.3f, %.3f"%(len(g),a/b,b/L,a/L)
        row(f"{name[0].upper()+name[1:]}: {kind}",f,['c-'+w])

head("The comparisons of catch-ups: the store with them over the store without, tasks sound in the leaf route and both; on the tasks where the rounds went past their answer; on the rest")
for w,name in WORDS:
    def f(p):
        r,c,n='r-'+w,'c-'+w,'n-'+w
        if not (ok(p,r) and ok(p,c) and ok(p,n)): return ""
        ks=both(p,c,n); R=data[p][r]
        late=[k for k in ks if sound(R[k]) and R[k][':rounds']+1>max(2,R[k][':size'])]; rest=[k for k in ks if k not in late]
        q=lambda g: "%.3f"%(sum(work(data[p][c][k]) for k in g)/sum(work(data[p][n][k]) for k in g)) if g else "-"
        return "%s; %s (%d tasks); %s"%(q(ks),q(late),len(late),q(rest))
    row(name[0].upper()+name[1:],f,['n-'+w])

head("Whole set: sound / impostors; cells and reads over the leaf route's cells")
row("Leaf route", lambda p: "%d / %d; 1.000"%counts(data[p]['leaf'])[:2])
def whole(arm):
    def f(p):
        if not ok(p,arm): return ""
        s,i,_,_=counts(data[p][arm]); return "%d / %d; %.3f"%(s,i,sum(work(t) for t in data[p][arm].values())/sum(t[':cells'] for t in data[p]['leaf'].values()))
    return f
row("Arm 6", whole('arm6'), 'arm6')
for w,name in WORDS:
    row(f"Rounds, {name}", whole('r-'+w), 'r-'+w)
    row(f"Wake-up store, {name}, catch-ups that only store", whole('n-'+w), 'n-'+w)
    row(f"Wake-up store, {name}", whole('c-'+w), 'c-'+w)

head("Programs that differ from the leaf route's, of the tasks where both found one; how many are larger")
def progs(arm):
    def f(p):
        if not ok(p,arm): return ""
        a=data[p]['leaf']; d=data[p][arm]; has=lambda t: isinstance(t[':size'],int)
        pb=[k for k in a if has(a[k]) and has(d[k])]
        return "%d of %d, %d larger, %d smaller"%(sum(1 for k in pb if a[k][':program']!=d[k][':program']),len(pb),
                 sum(1 for k in pb if d[k][':size']>a[k][':size']),sum(1 for k in pb if d[k][':size']<a[k][':size']))
    return f
row("Arm 6", progs('arm6'), 'arm6')
for w,name in WORDS:
    row(f"Rounds, {name}", progs('r-'+w), 'r-'+w)
    row(f"Wake-up store, {name}", progs('c-'+w), 'c-'+w)

def tot(p,arm):
    z=[0]*len(NAMES)
    for t in data[p][arm].values():
        w=t.get(':wake')
        if isinstance(w,list):
            for i,x in enumerate(w): z[i]+=x
    return dict(zip(NAMES,z)), sum(work(t) for t in data[p][arm].values())
head("What the store did, whole set")
for w,name in WORDS:
    arm='c-'+w
    if not any(ok(p,arm) for p,_ in SETS): continue
    def g(fn):
        def f(p):
            if not ok(p,arm): return ""
            z,wk=tot(p,arm); return fn(z,wk)
        return f
    row(f"{name}: label reads, share of its work", g(lambda z,wk: "%.3f"%(z['reads']/wk)))
    row(f"{name}: classes put to sleep, of those judged", g(lambda z,wk: "%.3f"%(z['slept']/max(1,z['judged']))))
    row(f"{name}: classes woken, of those put to sleep", g(lambda z,wk: "%.3f"%(z['woken']/max(1,z['slept']))))
    row(f"{name}: catch-up enumeration, share of its work", g(lambda z,wk: "%.3f"%(z['caught-cells']/wk)))
    row(f"{name}: comparisons of catch-ups; terms taken from them", g(lambda z,wk: "%s; %d"%(f"{z['compared']:,}",z['taken'])))
    row(f"{name}: classes given a smaller term (awake at the time)", g(lambda z,wk: "%d (%d)"%(z['shrunk'],z['shrunk-awake'])))
    row(f"{name}: steps ended by a catch-up; bounds raised inside a level; filters switched off", g(lambda z,wk: "%d; %d; %d"%(z['pauses'],z['mid-level'],z['off'])))
