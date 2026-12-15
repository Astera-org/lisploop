#!/usr/bin/env python3
"""Why is a node in static R0?  python3 chains.py OUT_DIR
Prints, for each static-R0 function that did not run in the dynamic sample, the boundary edge:
the last ancestor on its first-found path from a root that did run (or a root)."""
import csv, collections, glob, sys
out = sys.argv[1] if len(sys.argv) > 1 else '.'
rows = list(csv.DictReader(open(out + '/nodes.tsv'), delimiter='\t', quoting=csv.QUOTE_NONE))
byname = collections.defaultdict(list)
for r in rows: byname[r['name']].append(r)
dyn = collections.Counter()
for path in sorted(glob.glob(out + '/dyn-default*.tsv')):
    for d in csv.DictReader(open(path), delimiter='\t', quoting=csv.QUOTE_NONE):
        dyn[d['name']] += sum(int(v) for k, v in d.items() if k not in ('name', 'file', 'line', 'load'))
def ran(name):
    return dyn.get(name, 0) > 0
boundary = collections.defaultdict(list)
for r in rows:
    if r['class'] != 'R0' or r['kind'] != 'defun' or ran(r['name']): continue
    # walk up
    path = [r['name']]; cur = r
    while True:
        via = cur['r0_via']
        if via in ('root', ''): path.append('ROOT'); break
        path.append(via)
        if ran(via): break
        nxt = byname.get(via)
        if not nxt: break
        cur = nxt[0]
    boundary[(path[-1], path[-2])].append((r['file'], r['name'], int(r['lines'])))
for (a, b), fns in sorted(boundary.items(), key=lambda kv: -sum(x[2] for x in kv[1])):
    print(f"{a} -> {b}: {len(fns)} fns, {sum(x[2] for x in fns)} lines; files {sorted(set(x[0] for x in fns))}")
