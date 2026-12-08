#!/usr/bin/env python3
"""summ.py FILE...: what each abstraction would keep of the recorded work, summed over tasks."""
import sys, re, collections
def parse(text):
    # a small s-expression reader: lists, strings, numbers, symbols
    i=0; n=len(text)
    def rd():
        nonlocal i
        while i<n and text[i].isspace(): i+=1
        c=text[i]
        if c=='(':
            i+=1; out=[]
            while True:
                while text[i].isspace(): i+=1
                if text[i]==')': i+=1; return out
                out.append(rd())
        if c=='"':
            j=i+1; buf=[]
            while text[j]!='"':
                if text[j]=='\\': j+=1
                buf.append(text[j]); j+=1
            i=j+1; return ('str',''.join(buf))
        j=i
        while j<n and not text[j].isspace() and text[j] not in '()': j+=1
        tok=text[i:j]; i=j
        try: return int(tok)
        except ValueError:
            try: return float(tok)
            except ValueError: return tok
    return rd()
def plist(l): return {l[k]:l[k+1] for k in range(0,len(l)-1,2)}
def load(files):
    tasks=[]
    for f in files:
        for line in open(f):
            line=line.strip()
            if line: tasks.append(plist(parse(line)))
    return tasks
if __name__=='__main__':
    tasks=load(sys.argv[1:])
    tot=collections.Counter(); kept=collections.defaultdict(collections.Counter); hist=collections.defaultdict(collections.Counter)
    verdicts=collections.Counter(t[':verdict'] for t in tasks)
    for t in tasks:
        tot['cells']+=t[':cells']
        for (k,_,v) in [(e[0],e[1],e[2]) for e in t[':ledger']] if t[':ledger'] and t[':ledger']!='nil' else []:
            tot['ledger '+k]+=v
        banks=t[':banks'] if t[':banks']!='nil' else []
        for b in banks:
            b=plist(b)
            tot['bank enum']+=b[':enum']; tot['bank compare']+=b[':compare']
            tot['bounded']+=b.get(':bounded',0)
            if b[':kept']=='nil' or not b[':kept']:
                tot['open enum']+=b[':enum']; continue
            tot['target enum']+=b[':enum']; tot['target compare']+=b[':compare']; tot['target classes']+=b[':classes']
            tot['target banks']+=1
            if b[':answer']!='nil': tot['answer enum']+=b[':enum']; tot['answer compare']+=b[':compare']; tot['answer banks']+=1
            for a in b[':kept']:
                name=a[0][1]; d=plist(a[1:])
                if ':hist' in d:
                    h=d.pop(':hist')
                    for k,v in enumerate(h): hist[name][k]+=v
                for mode,v in d.items():
                    c=kept[(name,mode)]
                    c['enum']+=v[0]; c['compare']+=v[1]; c['stored']+=v[2]; c['lost']+=v[3]
                    if len(v)>5: c['reads']+=v[5]
                    if b[':answer']!='nil': c['a-enum']+=v[0]; c['a-compare']+=v[1]
    print(f"{len(tasks)} tasks: {dict(verdicts)}; cells {tot['cells']:,}")
    print("ledger: "+", ".join(f"{k[7:]} {v:,}" for k,v in sorted(tot.items()) if k.startswith('ledger ')))
    print(f"banks: enumeration {tot['bank enum']:,} (of which in banks with no target {tot['open enum']:,}); "
          f"target banks {tot['target banks']:,}: enumeration {tot['target enum']:,}, comparison {tot['target compare']:,}, classes {tot['target classes']:,}; "
          f"banks that gave an answer {tot['answer banks']:,}: enumeration {tot['answer enum']:,}, comparison {tot['answer compare']:,}")
    print(f"enumeration while a look-ahead was installed (a term held under the size-order rule): {tot['bounded']:,}")
    base=tot['target enum']+tot['target compare']
    abase=tot['answer enum']+tot['answer compare']
    print(f"{'abstraction':10s} {'filter':9s} {'enum kept':>16s} {'compare kept':>16s} {'kept/base':>9s} {'answer banks':>12s} {'whole':>7s} {'stored':>12s} {'lost':>5s} {'label reads':>14s} {'net whole':>9s}")
    for (name,mode),c in kept.items():
        k=c['enum']+c['compare']
        whole=tot['cells']-base+k
        ak=c['a-enum']+c['a-compare']
        print(f"{name:10s} {mode[1:]:9s} {c['enum']:16,d} {c['compare']:16,d} {k/base if base else 0:9.3f} {ak/abase if abase else 0:12.3f} {tot['cells']/whole:6.2f}x {c['stored']:12,d} {c['lost']:5d} {c['reads']:14,d} {tot['cells']/(whole+c['reads']):8.3f}x")
    if hist:
        print("classes by slack (bound less size) and bound H: share with H > slack (cannot be in an answer of the bound's size), and of those the share that a one-step filter also drops (slack <= 1)")
        for name,h in hist.items():
            total=sum(h.values()); out=[]; dropped=0; one=0
            for slack in range(7):
                row=[h[slack*6+b] for b in range(6)]
                n=sum(row)
                if not n: continue
                drop=sum(row[b] for b in range(6) if (b==5 or b>slack))
                dropped+=drop
                if slack<=1: one+=drop
                out.append(f"slack {slack}: {n:,} classes, {drop/n:.1%} dropped; H=0..3,4+,none: "+" ".join(f"{x/n:.1%}" for x in row))
            print(f" {name}: {total:,} class-problem pairs, {dropped/total:.2%} dropped, {one/total:.2%} by one step alone")
            for o in out: print("    "+o)

def shards(pattern):
    """The files of one run. Where PATTERN ends in .[0-9]*.out it is NAME.SHARD.out alone: as a
    glob it would also take the files of a run whose name goes on with a number, a-kl-e0.02 for
    a-kl-e0, and their lines would replace the run's own."""
    import glob, re
    files = sorted(glob.glob(pattern))
    tail = '.[0-9]*.out'
    if pattern.endswith(tail) and not glob.has_magic(pattern[:-len(tail)]):
        stem = len(pattern) - len(tail)
        files = [f for f in files if re.fullmatch(r'\.\d+\.out', f[stem:])]
    return files
