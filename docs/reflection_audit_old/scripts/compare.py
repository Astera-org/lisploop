#!/usr/bin/env python3
"""Compare arms of exp/writeback.lisp task by task.
   compare.py BASE.out OTHER.out [OTHER.out ...]
Prints each task whose verdict differs from the base, or whose cells differ by a factor of 1.5
or more, and the totals over the tasks that are sound in both."""
import re, sys

def read(path):
    rows = {}
    for line in open(path):
        m = re.match(r'^(\S+)\s+(\S+)\s+([\d,]+) cells\s+([\d.]+) s\s*(.*)$', line)
        if m:
            rows[m.group(1)] = (m.group(2), int(m.group(3).replace(',', '')), m.group(5).strip())
    return rows

base = read(sys.argv[1])
for path in sys.argv[2:]:
    other = read(path)
    print(f'\n== {path} against {sys.argv[1]}')
    both = [(n, base[n][1], other[n][1]) for n in base if n in other and base[n][0] == 'sound' and other[n][0] == 'sound']
    for n in base:
        if n not in other:
            continue
        (v0, c0, p0), (v1, c1, p1) = base[n], other[n]
        ratio = c0 / max(1, c1)
        if v0 != v1 or ratio >= 1.5 or ratio <= 1 / 1.5:
            print(f'  {n:15s} {v0:16s} {c0:>13,d}  ->  {v1:16s} {c1:>13,d}   x{ratio:8.2f}')
    s0 = sum(c for _, c, _ in both); s1 = sum(c for _, _, c in both)
    print(f'  sound in both: {len(both)} tasks, {s0:,d} -> {s1:,d} cells (x{s0 / max(1, s1):.2f})')
    import math
    if both:
        g = math.exp(sum(math.log(a / max(1, b)) for _, a, b in both) / len(both))
        print(f'  geometric mean of the ratio over those tasks: x{g:.2f}')
    print(f'  sound: {sum(1 for n in base if base[n][0] == "sound")} -> {sum(1 for n in other if other[n][0] == "sound")};'
          f' all cells: {sum(base[n][1] for n in base):,d} -> {sum(other[n][1] for n in other):,d}')
