#!/usr/bin/env python3
"""Tables from the ledger arm of exp_p_ledger.lisp: where the cells of the default search go, by
route and by whether the problem has a wanted column, and what share lies on the answer's path."""
import sys, collections, statistics
d = sys.argv[1]
for name in ['lf250', 'eclist', 'sygus', '1darc']:
    rows = []
    for line in open(f'{d}/ledger-{name}.txt'):
        head, tail, kinds = (line.split('|') + [''])[:3]
        f = head.split()
        kv = dict(x.split('=', 1) for x in f[2:])
        led = {}
        for tok in tail.split():
            k, v = tok.rsplit('=', 1); led[k] = int(v)
        kd = {}
        for tok in kinds.split():
            k, v = tok.rsplit('=', 1); kd[k] = int(v)
        rows.append((f[0], f[1], kv, led, kd))
    tot = sum(int(r[2]['cells']) for r in rows)
    mism = sum(1 for r in rows if r[2]['cells'] != r[2]['recorded-cells'])
    anom = sum(int(r[2]['anomalies']) for r in rows)
    multi = sum(1 for r in rows if int(r[2]['roots']) > 1)
    print(f"\n{name}: {len(rows)} tasks, {tot/1e6:,.0f}M cells; cells differ from record on {mism}; steps not placed {anom}; tasks with more than one root {multi}")
    for label, pick in [('all tasks', lambda r: True), ('sound', lambda r: r[2]['recorded'] == 'sound'),
                        ('unsolved', lambda r: r[2]['recorded'] == 'unsolved')]:
        sel = [r for r in rows if pick(r)]
        agg = collections.Counter()
        for r in sel:
            for k, v in r[3].items(): agg[k] += v
        t = sum(agg.values()) or 1
        top = ', '.join(f"{k} {100*v/t:.1f}%" for k, v in agg.most_common(7))
        wanted = sum(v for k, v in agg.items() if k.endswith('/wanted'))
        print(f"  {label:9s} {len(sel):4d} tasks {t/1e6:9,.0f}M  wanted-column problems {100*wanted/t:5.1f}%  | {top}")
        kagg = collections.Counter()
        for r in sel:
            for k, v in r[4].items(): kagg[k] += v
        if kagg:
            print("            by what the problem is asked for: " + ', '.join(f"{k} {100*v/t:.1f}%" for k, v in kagg.most_common(8)))
    sound = [r for r in rows if r[2]['recorded'] == 'sound' and int(r[2]['path']) >= 0]
    c = sum(int(r[2]['total']) for r in sound); p = sum(int(r[2]['path']) for r in sound)
    ratios = sorted(int(r[2]['total']) / max(1, int(r[2]['path'])) for r in sound)
    big = [r for r in sound if int(r[2]['total']) >= 1_000_000]
    cb = sum(int(r[2]['total']) for r in big); pb = sum(int(r[2]['path']) for r in big)
    win = collections.Counter(r[2]['winners'] for r in sound)
    print(f"  on the answer's path (sound, {len(sound)}): {p/1e6:,.1f}M of {c/1e6:,.1f}M cells = {100*p/c:.1f}%; so a route oracle saves at most {c/p:.2f}x")
    print(f"    per task total/path: median {statistics.median(ratios):.2f}, upper quartile {ratios[3*len(ratios)//4]:.2f}, max {ratios[-1]:.1f}")
    if big: print(f"    tasks of 1M cells or more ({len(big)}): {100*pb/cb:.1f}% on the path")
    print(f"    route of the root on the path: {dict(win.most_common(6))}")
