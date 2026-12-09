#!/usr/bin/env python3
"""pubtab.py DIR ARM ...: the wake-up store on the four public sets, from what gates/public.lisp
printed for each arm (DIR/ARM.txt) and the counts that wake_public.lisp wrote (DIR/ARM.counts.SET.*).
Markdown."""
import sys, re, glob, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from summ import parse, plist
DIR=sys.argv[1]; ARMS=sys.argv[2:]
SETS=[('lf250','LF250'),('eclist','DreamCoder'),('sygus','SyGuS'),('1darc','1D-ARC')]
NAMES='reads judged slept woken caught caught-cells shrunk shrunk-awake pauses mid-level off audit-missing compared taken'.split()
LABEL={'none':'The wrappers, no bank filtered','types':'Types only','handj':'Hand words','kl0':'Chosen words',
       'k0':'Chosen from the kernel grammar',
       'wake_public_none':'The wrappers, no bank filtered','wake_public_types':'Types only',
       'wake_public_handj':'Hand words (post-eval store)','wake_public_kl0':'Chosen words (post-eval store)',
       'wake_plus_public_handj':'Hand words (Knuth + pre-eval store)',
       'wake_plus_public_kl0':'Chosen words (Knuth + pre-eval store)',
       'plus_handj':'Hand words (Knuth + pre-eval store)','plus_kl0':'Chosen words (Knuth + pre-eval store)'}
def gate(arm):
    out={}; cur=None
    for line in open(f"{DIR}/{arm}.txt"):
        m=re.match(r'(\S+), .*: (\d+) tasks',line)
        if m: cur=m.group(1); out[cur]={'lines':[]}; continue
        if cur is None: continue
        m=re.match(r'\s+sound (\d+), impostors (\d+), not determined (\d+), unsolved (\d+); ([\d,]+) cells',line)
        if m and 'now' not in out[cur]: out[cur]['now']=tuple(int(x.replace(',','')) for x in m.groups()); continue
        m=re.match(r'\s+the record, on the same \d+ tasks: sound (\d+), impostors (\d+), not determined (\d+), unsolved (\d+); ([\d,]+) cells',line)
        if m: out[cur]['record']=tuple(int(x.replace(',','')) for x in m.groups()); continue
        if line.strip(): out[cur]['lines'].append(line.strip())
    return out
def counts(arm,st):
    z=[0]*len(NAMES); banks=[0]*6; cells=0; led={}; n=0
    for f in glob.glob(f"{DIR}/{arm}.counts.{st}.*"):
        for line in open(f):
            line=line.strip()
            if not line: continue
            t=plist(parse(line)); n+=1; cells+=t[':cells']
            for i,x in enumerate(t[':wake']): z[i]+=x
            for i,x in enumerate(t[':banks']): banks[i]+=x
            if isinstance(t[':ledger'],list):
                for e in t[':ledger']: led[e[0]]=led.get(e[0],0)+e[-1]
    return dict(zip(NAMES,z)),banks,cells,led,n
G={a:gate(a) for a in ARMS}
def head(first): print(f"\n| {first} | "+" | ".join(n for _,n in SETS)+" |"); print("|:--|"+"--:|"*len(SETS))
head("Default search, no library: sound / impostors / not determined / unsolved; cells")
a0=ARMS[0]
print("| The record | "+" | ".join("%d / %d / %d / %d; %s"%(*G[a0][s]['record'][:4],f"{G[a0][s]['record'][4]:,}") if s in G[a0] else "" for s,_ in SETS)+" |")
for a in ARMS:
    print(f"| {LABEL.get(a,a)} | "+" | ".join("%d / %d / %d / %d; %s (%.3f)"%(*G[a][s]['now'][:4],f"{G[a][s]['now'][4]:,}",G[a][s]['now'][4]/G[a][s]['record'][4]) if s in G[a] and 'now' in G[a][s] else "" for s,_ in SETS)+" |")
head("Against the record, task by task")
for a in ARMS:
    print(f"| {LABEL.get(a,a)} | "+" | ".join("; ".join(l for l in G[a][s]['lines'] if not l.startswith('GATE'))[:400] if s in G[a] else "" for s,_ in SETS)+" |")
head("Where the store could act")
for a in ARMS:
    if a=='none': continue
    C={s:counts(a,s) for s,_ in SETS}
    def r(name,f): print(f"| {LABEL.get(a,a)}: {name} | "+" | ".join(f(*C[s]) if C[s][4] else "" for s,_ in SETS)+" |")
    r("banks with the bound in force, switched off, never given one", lambda z,b,c,l,n: "%d, %d, %d"%(b[3],b[4],b[5]))
    r("their shares of the enumeration", lambda z,b,c,l,n: "%.3f, %.3f, %.3f"%tuple(x/max(1,sum(b[:3])) for x in b[:3]))
    r("enumeration in bounded banks, share of all cells", lambda z,b,c,l,n: "%.3f"%(b[0]/c))
    r("label reads, share of all cells", lambda z,b,c,l,n: "%.3f"%(z['reads']/c))
    print(f"| {LABEL.get(a,a)}: cells without the label reads, over the record | "+" | ".join("%.3f"%((C[s][2]-C[s][0]['reads'])/G[a][s]['record'][4]) if C[s][4] and s in G[a] else "" for s,_ in SETS)+" |")
    r("classes put to sleep of those judged; woken of those", lambda z,b,c,l,n: "%.3f; %.3f"%(z['slept']/max(1,z['judged']),z['woken']/max(1,z['slept'])))
    r("comparisons of catch-ups; terms taken; steps ended; raises inside a level; filters switched off", lambda z,b,c,l,n: "%s; %d; %d; %d; %d"%(f"{z['compared']:,}",z['taken'],z['pauses'],z['mid-level'],z['off']))
