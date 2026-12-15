import csv, sys, glob
def rd(p):
    with open(p) as f: return {r['task']: r for r in csv.DictReader(f, delimiter='\t')}
rank={'checked':1,'miss':0,'wrong':-1}
def summ(d):
    return dict(checked=sum(r['verdict']=='checked' for r in d.values()), wrong=sum(r['verdict']=='wrong' for r in d.values()),
                search=sum(int(r['search']) for r in d.values()), paid=sum(int(r['search'])+int(r['verification']) for r in d.values()))
arms={}
for p in sorted(glob.glob('/tmp/claude-1000/s/059147338321/scratchpad/agents/x5/static/*.tsv')):
    arms[p.split('/')[-1][:-4]] = rd(p)
R='/home/tlh24/lisploop/v2/gates/results/x5-frozen-20261212/v2/gates/results/'
for run in ('b1901','b2919','t1901','t2919'):
    for h in ('h01','h10'):
        for arm in ('flat','library','full'):
            arms[f'{run}-{h}-{arm} (agent)'] = rd(R+f'{run}/score/{h}/{arm}/tasks.tsv')
arms['b1901-h01-cold (agent)'] = rd(R+'b1901/score/h01/cold/tasks.tsv')
for k,d in arms.items():
    s=summ(d); print(f'{k:36} n={len(d)} checked {s["checked"]:3d} wrong {s["wrong"]:2d} search {s["search"]/1e6:8.1f}M paid {s["paid"]/1e6:8.1f}M')
def pair(a,b):
    A,B=arms[a],arms[b]
    g=sum(rank[A[k]['verdict']]>rank[B[k]['verdict']] for k in A); l=sum(rank[A[k]['verdict']]<rank[B[k]['verdict']] for k in A)
    com=[k for k in A if A[k]['verdict']=='checked' and B[k]['verdict']=='checked']
    ca=sum(int(A[k]['search']) for k in com); cb=sum(int(B[k]['search']) for k in com)
    print(f'{a} vs {b}: gains {g} losses {l}; common {len(com)} search {ca/1e6:.1f}M vs {cb/1e6:.1f}M')
for other in [k for k in arms if k.endswith('full (agent)')]:
    if 'pinned' in arms: pair('pinned', other)
