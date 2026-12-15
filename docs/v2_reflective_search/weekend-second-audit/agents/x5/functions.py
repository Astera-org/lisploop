import csv, re
from pathlib import Path
R = Path('/home/tlh24/lisploop/v2/gates/results/x5-functions-20261213-r2/v2/gates/results')
def tasks(p):
    with open(p) as f: return {r['task']: r for r in csv.DictReader(f, delimiter='\t')}
rank = {'checked':1,'miss':0,'wrong':-1}
head = re.compile(r':wall (\S+) :work (\d+) .*?:total (\d+) ')
def total_at(path):
    # read :ledger total from last event <= state? use the checkpoint-associated journal instead
    return None
tot = dict(c1=0,w1=0,c10=0,w10=0,g=0,l=0,saved=0,common=0,ncommon=0,train=0, cold_paid=0, full10_paid=0, cold_c=0, cold_w=0)
for order in ('31981','36913'):
    for arm in 'nolf':
        run = arm+order
        a = tasks(R/run/'score'/'h01'/'full'/'tasks.tsv'); b = tasks(R/run/'score'/'h10'/'full'/'tasks.tsv')
        c = tasks(R/run/'score'/'h10'/'cold'/'tasks.tsv')
        paid = lambda r: int(r['search'])+int(r['verification'])
        c1 = sum(r['verdict']=='checked' for r in a.values()); w1 = sum(r['verdict']=='wrong' for r in a.values())
        c10 = sum(r['verdict']=='checked' for r in b.values()); w10 = sum(r['verdict']=='wrong' for r in b.values())
        g = sum(rank[b[k]['verdict']]>rank[a[k]['verdict']] for k in a); l = sum(rank[b[k]['verdict']]<rank[a[k]['verdict']] for k in a)
        saved = sum(paid(a[k])-paid(b[k]) for k in a)
        com = [k for k in a if a[k]['verdict']=='checked' and b[k]['verdict']=='checked']
        comsaved = sum(paid(a[k])-paid(b[k]) for k in com)
        # training cells at hour 1 and hour 10 from the journal: first event crossing each hour
        t1=t10=None; last=0
        for line in open(R/run/'events.sexp'):
            m = re.search(r':new-time (\S+) :cpu \S+ :wall (\S+) :work (\d+) ', line)
            mt = re.search(r' :total (\d+) :archive', line)
            wall = float(m.group(2).replace('d','e')); total=int(mt.group(1))
            if t1 is None and wall>=3600: t1=total
            if t10 is None and wall>=36000: t10=total
            last=total
        if t10 is None: t10=last
        print(run, len(a), f'h1 {c1}/{w1} h10 {c10}/{w10} gains/losses {g}/{l} saved {saved/1e6:.2f}M common {len(com)} saved-on-common {comsaved/1e6:.2f}M train h1 {t1/1e9:.2f}B h10 {t10/1e9:.2f}B delta {(t10-t1)/1e12:.3f}T',
              'cold', sum(r['verdict']=='checked' for r in c.values()), sum(r['verdict']=='wrong' for r in c.values()), f'cold paid {sum(map(paid,c.values()))/1e6:.1f}M full10 paid {sum(map(paid,b.values()))/1e6:.1f}M full1 paid {sum(map(paid,a.values()))/1e6:.1f}M')
        for k,v in dict(c1=c1,w1=w1,c10=c10,w10=w10,g=g,l=l,saved=saved,common=comsaved,ncommon=len(com),train=t10-t1).items(): tot[k]+=v
print({k:(v/1e6 if k in('saved','common') else v/1e12 if k=='train' else v) for k,v in tot.items()})
print('repetitions to repay', tot['train']/tot['saved'])
