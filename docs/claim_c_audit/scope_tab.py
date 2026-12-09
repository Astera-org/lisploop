#!/usr/bin/env python3
"""Tables from the scope and budget arms of exp_p_ledger.lisp.   scope_tab.py OUT-DIR LABEL"""
import sys, os, statistics, collections
d, label = sys.argv[1], sys.argv[2]
for name in ['lf250', 'eclist', 'sygus', '1darc']:
    path = f'{d}/{label}-{name}.txt'
    if not os.path.exists(path): continue
    rows = []
    for line in open(path):
        head, _, prog = line.partition('|'); f = head.split()
        kv = dict(x.split('=', 1) for x in f[2:]); kv['name'] = f[0]; rows.append(kv)
    c = sum(int(r['cells']) for r in rows); rc = sum(int(r['recorded-cells']) for r in rows)
    sound = [r for r in rows if r['status'] == 'solved' and r['score'] == r['held']]
    fits = [r for r in rows if r['status'] == 'solved' and r['score'] != r['held']]
    status = collections.Counter(r['status'] for r in rows)
    if label.startswith('scope'):
        ratios = sorted(int(r['recorded-cells']) / max(1, int(r['cells'])) for r in sound)
        g = statistics.mean(int(r['grammar']) for r in rows)
        print(f"{name}: {len(rows)} tasks sound in the record, grammar cut from 17 operators to {g:.1f} on the mean; "
              f"sound {len(sound)}, impostors {len(fits)}, the recorded program again {sum(int(r['same']) for r in rows)}; "
              f"cells {rc/1e6:,.1f}M -> {c/1e6:,.1f}M ({rc/c:.2f}x); a task: median {statistics.median(ratios):.2f}x, "
              f"upper quartile {ratios[3*len(ratios)//4]:.2f}x")
    else:
        print(f"{name}: {len(rows)} tasks unsolved in the record; now sound {len(sound)}, impostors {len(fits)}, "
              f"{dict(status)}; cells {rc/1e6:,.0f}M -> {c/1e6:,.0f}M")
        for r in sound: print(f"    sound {r['name']} {int(r['cells'])/1e6:,.0f}M")
