#!/usr/bin/env python3
"""List the tasks whose verdict differs between two runs, with the programs.
   diff-verdicts.py BASE.out OTHER.out"""
import re, sys

def read(path):
    rows = {}
    for line in open(path):
        m = re.match(r'^(\S+)\s+(\S+)\s+([\d,]+) cells\s+([\d.]+) s\s*(.*)$', line)
        if m:
            rows[m.group(1)] = (m.group(2), int(m.group(3).replace(',', '')), m.group(5).strip())
    return rows

a, b = read(sys.argv[1]), read(sys.argv[2])
moves = {}
for n in a:
    if n in b and a[n][0] != b[n][0]:
        moves.setdefault((a[n][0], b[n][0]), []).append(n)
for (x, y), names in sorted(moves.items()):
    print(f'{x} -> {y}: {len(names)}')
    for n in names:
        print(f'   {n}  {a[n][1]:,d} -> {b[n][1]:,d}')
        print(f'      was: {a[n][2][:230]}')
        print(f'      now: {b[n][2][:230]}')
