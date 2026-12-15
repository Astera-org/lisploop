#!/usr/bin/env python3
"""Compare attribution runs. Lines are Lisp plists written by probe.lisp."""
import re, sys, os, collections

D = os.path.dirname(os.path.abspath(__file__)) + '/' + os.environ.get('RUNS', 'runs')
SETS = os.environ.get('SETS', 'lf250 eclist sygus 1darc x4').split()
CFGS = sys.argv[1:] or ['head', 'work', 'off', 'noguard', 'sep0', 'nocuts']


def parse(path):
    out = {}
    if not os.path.exists(path):
        return out
    for line in open(path):
        m = re.search(r':place (\d+) :name (\S+) :verdict :(\S+) :cells (\d+)', line)
        if not m:
            continue
        w = re.search(r':winner (\S+)', line)
        p = re.search(r':program (.*)\)\s*$', line)
        out[m.group(2)] = dict(verdict=m.group(3).lower(), cells=int(m.group(4)),
                               winner=(w.group(1).lower() if w else None),
                               program=(p.group(1) if p else None))
    return out


def tally(rows):
    c = collections.Counter(r['verdict'] for r in rows.values())
    return c


tot = {c: collections.Counter() for c in CFGS}
cells = {c: 0 for c in CFGS}
allr = {}
for s in SETS:
    print(f'== {s}')
    for c in CFGS:
        rows = parse(f'{D}/{s}-{c}.txt')
        allr[(s, c)] = rows
        t = tally(rows)
        tot[c].update(t)
        cells[c] += sum(r['cells'] for r in rows.values())
        und = sum(v for k, v in t.items() if k.startswith('underdetermined'))
        print(f'  {c:8s} n={len(rows):3d} sound={t["sound"]:3d} impostor={t["impostor"]:2d} undet={und:2d} '
              f'unsolved={t["unsolved"]:3d} other={len(rows)-t["sound"]-t["impostor"]-und-t["unsolved"]:2d} '
              f'cells={sum(r["cells"] for r in rows.values()):>15,d} '
              f'partition-wins={sum(1 for r in rows.values() if r["winner"]==":partition")}')
print('== all sets')
for c in CFGS:
    t = tot[c]
    und = sum(v for k, v in t.items() if k.startswith('underdetermined'))
    print(f'  {c:8s} n={sum(t.values()):3d} sound={t["sound"]:3d} impostor={t["impostor"]:2d} undet={und:2d} '
          f'unsolved={t["unsolved"]:3d} cells={cells[c]:>15,d}')

# pairwise detail
pairs = [('work', 'off'), ('work', 'noguard'), ('work', 'sep0'), ('work', 'nocuts'), ('head', 'work'), ('head', 'off')]
for a, b in pairs:
    if a not in CFGS or b not in CFGS:
        continue
    print(f'\n## {a} vs {b}')
    moved = samep = diffprog = diffcells = 0
    ca = cb = 0
    common_a = common_b = 0
    for s in SETS:
        ra, rb = allr[(s, a)], allr[(s, b)]
        for name in ra:
            if name not in rb:
                continue
            x, y = ra[name], rb[name]
            ca += x['cells']; cb += y['cells']
            if x['verdict'] == 'sound' and y['verdict'] == 'sound':
                common_a += x['cells']; common_b += y['cells']
            if x['verdict'] != y['verdict']:
                moved += 1
                print(f'   {s}/{name}: {a}={x["verdict"]} ({x["cells"]:,}, {x["winner"]}) {b}={y["verdict"]} ({y["cells"]:,}, {y["winner"]})')
                print(f'       {a}: {x["program"]}\n       {b}: {y["program"]}')
            elif x['program'] != y['program']:
                diffprog += 1
            elif x['cells'] != y['cells']:
                diffcells += 1
            else:
                samep += 1
    print(f'   verdicts moved {moved}; same verdict other program {diffprog}; same program other cells {diffcells}; identical {samep}')
    print(f'   cells {a}={ca:,} {b}={cb:,} ratio {a}/{b}={ca/max(cb,1):.4f}; on common sound {common_a:,} vs {common_b:,} ratio {common_a/max(common_b,1):.4f}')
