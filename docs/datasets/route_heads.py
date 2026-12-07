"""heads.py RESULT-FILE...: for each file, the outermost operator of every sound program, counted
into the kernel's routes by name (tabulate, scan, fold, gather/where, if, a library call, other)."""
import re
import sys
from collections import Counter

PRIMS = {'tabulate', 'scan', 'fold', 'gather', 'where', 'if', 'at', 'length', 'try',
         '+', '-', '*', '/', 'mod', '<', '=', 'min', 'max', 'tuple', 'list'}

for path in sys.argv[1:]:
    heads = Counter()
    n = 0
    for line in open(path):
        parts = line.rstrip('\n').split(' | ')
        head = parts[0].split()
        if len(head) < 3 or head[2] != 'sound' or len(parts) < 3:
            continue
        program = parts[2].strip()
        n += 1
        m = re.match(r'\(([^\s()]+)', program)
        if not m:
            heads['a leaf (a parameter or constant)'] += 1
        elif m.group(1) in PRIMS:
            heads[m.group(1)] += 1
        else:
            heads['a library function'] += 1
    print('%s: %d sound' % (path.split('/')[-1], n))
    for name, count in heads.most_common():
        print('   %-34s %4d  %3.0f%%' % (name, count, 100.0 * count / max(n, 1)))
