import csv, json, sys
from pathlib import Path
R = Path('/home/tlh24/lisploop/v2/gates/results/x5-frozen-20261212/v2/gates/results')
def tasks(p):
    with open(p) as f:
        return list(csv.DictReader(f, delimiter='\t'))
def summ(rows):
    return dict(n=len(rows), checked=sum(r['verdict']=='checked' for r in rows), wrong=sum(r['verdict']=='wrong' for r in rows),
                search=sum(int(r['search']) for r in rows), ver=sum(int(r['verification']) for r in rows))
for run in ('b1901','b2919','t1901','t2919'):
    print('==', run)
    for h in ('h01','h10'):
        d = R/run/'score'/h
        rec = tasks(d/'info'/'recovery.tsv')
        cat = [r for r in rec if int(r['id']) < 61]
        pinned = [r for r in cat if r['pinned']=='1']
        def ok(r, col): return r[col].lower()=='checked'
        print(h, 'catalog solved(entry):', sum(r['entry'] not in ('NIL','') for r in cat),
              'held checked:', sum(ok(r,'held') for r in cat), 'wide checked:', sum(ok(r,'wide') for r in cat),
              '| pinned', len(pinned), 'held', sum(ok(r,'held') for r in pinned), 'wide', sum(ok(r,'wide') for r in pinned),
              '| catalog entries active general/witness:', sum(r['general']=='1' for r in cat), sum(r['witness']=='1' for r in cat),
              '| stream solved', sum(r['entry'] not in ('NIL','') for r in rec if int(r['id'])>=61), 'wide-checked', sum(ok(r,'wide') for r in rec if int(r['id'])>=61))
        for arm in ('cold','library','full'):
            s = summ(tasks(d/arm/'tasks.tsv'))
            print('   ', arm, s, 'paid', s['search']+s['ver'])
    # ten-hour vs one-hour on full
    a = {r['task']: r for r in tasks(R/run/'score'/'h01'/'full'/'tasks.tsv')}
    b = {r['task']: r for r in tasks(R/run/'score'/'h10'/'full'/'tasks.tsv')}
    rank = {'checked':1,'miss':0,'wrong':-1}
    gains = sum(rank[b[k]['verdict']]>rank[a[k]['verdict']] for k in a); losses = sum(rank[b[k]['verdict']]<rank[a[k]['verdict']] for k in a)
    pa = sum(int(r['search'])+int(r['verification']) for r in a.values()); pb = sum(int(r['search'])+int(r['verification']) for r in b.values())
    common = [k for k in a if a[k]['verdict']=='checked' and b[k]['verdict']=='checked']
    ca = sum(int(a[k]['search']) for k in common); cb = sum(int(b[k]['search']) for k in common)
    print('  h01->h10 full: gains', gains, 'losses', losses, 'paid delta (h10-h01) M', (pb-pa)/1e6, 'common ratio h01/h10', round(ca/cb,3) if cb else None, 'ncommon', len(common))
