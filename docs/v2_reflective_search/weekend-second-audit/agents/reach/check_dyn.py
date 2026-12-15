#!/usr/bin/env python3
"""Soundness check of the static classes against the dynamic runs.
   python3 check_dyn.py OUT_DIR
A function that ran under default solve-task must be static R0; one that ran in the default X5
agenda must be in the static default-X5 reach. Prints violations (there should be none)."""
import csv, glob, os, sys
out = sys.argv[1] if len(sys.argv) > 1 else 'out'
rows = {(r['name'], r['file']): r for r in csv.DictReader(open(out + '/nodes.tsv'), delimiter='\t', quoting=csv.QUOTE_NONE)
        if r['kind'] == 'defun'}
def hits(pattern, skip=('name', 'file', 'line', 'load')):
    """Calls per function, summed over the result files that match PATTERN; None if there is none."""
    d, paths = {}, sorted(glob.glob(pattern))
    for path in paths:
        for r in csv.DictReader(open(path), delimiter='\t', quoting=csv.QUOTE_NONE):
            k = (r['name'], r['file'])
            d[k] = d.get(k, 0) + sum(int(v) for k2, v in r.items() if k2 not in skip)
    return d if paths else None
bad = 0
d = hits(out + '/dyn-default*.tsv')
if d is not None:
    v = [k for k, n in d.items() if n > 0 and rows[k]['class'] != 'R0']
    bad += len(v)
    print(f"default solve-task: {sum(1 for n in d.values() if n > 0)} functions ran; "
          f"{sum(1 for r in rows.values() if r['class'] == 'R0')} static R0; ran but not R0: {len(v)}")
    for k in v: print('   VIOLATION', k, rows[k]['class'], rows[k]['unlocked_by'], rows[k]['needs'])
for name in ('dyn-x5.tsv',):
    d = hits(out + '/' + name)
    if d is not None:
        v = [k for k, n in d.items() if n > 0 and rows[k]['in_x5_default'] != '1']
        bad += len(v)
        print(f"{name}: {sum(1 for n in d.values() if n > 0)} functions ran; "
              f"{sum(1 for r in rows.values() if r['in_x5_default'] == '1')} in static default-X5 reach; ran but not in it: {len(v)}")
        for k in v: print('   VIOLATION', k, rows[k]['class'])
d = hits(out + '/dyn-x5-*.tsv')
if d is not None:
    v = [k for k, n in d.items() if n > 0 and rows[k]['in_x5_runner_options'] != '1']
    bad += len(v)
    print(f"X5 runs with option flags: {sum(1 for n in d.values() if n > 0)} functions ran; "
          f"{sum(1 for r in rows.values() if r['in_x5_runner_options'] == '1')} in the static reach of the runner "
          f"with its options free; ran but not in it: {len(v)}")
    for k in v: print('   VIOLATION', k, rows[k]['class'])
sys.exit(1 if bad else 0)
