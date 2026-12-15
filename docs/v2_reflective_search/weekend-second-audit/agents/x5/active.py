import csv
from pathlib import Path
R = Path('/home/tlh24/lisploop/v2/gates/results/x5-frozen-20261212/v2/gates/results')
def rd(p):
    with open(p) as f: return list(csv.DictReader(f, delimiter='\t'))
for run in ('b1901','b2919','t1901','t2919'):
    for h in ('h01','h10'):
        rec = rd(R/run/'score'/h/'info'/'recovery.tsv'); ent = rd(R/run/'score'/h/'info'/'entries.tsv')
        cat = [r for r in rec if int(r['id'])<61]
        pinned = [r for r in cat if r['pinned']=='1']
        act = lambda r: r['general']=='1' or r['witness']=='1'
        active = [e for e in ent if e['active']=='1']
        from_cat = sum(1 for e in active if e['solutions'] and any(int(x)<61 for x in e['solutions'].split(',')))
        from_stream = sum(1 for e in active if e['solutions'] and all(int(x)>=61 for x in e['solutions'].split(',')))
        derived = sum(1 for e in active if not e['solutions'])
        kinds = {}
        for e in active: kinds[e['kind']] = kinds.get(e['kind'],0)+1
        hours = {}
        for e in active: hours[e['hour']] = hours.get(e['hour'],0)+1
        print(run, h, 'archive', len(ent), 'active', len(active), '| pinned ops whose solution is deployed:', sum(act(r) for r in pinned), '/51; catalog', sum(act(r) for r in cat), '/61',
              '| active from catalog task', from_cat, 'from stream task', from_stream, 'derived (no task)', derived, 'kinds', kinds, 'birth hours', dict(sorted(hours.items())),
              'guards', sum(1 for e in active if e['guard'] not in ('NIL','')))
