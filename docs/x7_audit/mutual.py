#!/usr/bin/env python3
"""Tasks sound in both of two arms: the speed-up in sum (the gate's column) and its median over tasks.
   mutual.py ROWSDIR SUITE BASE ARM [ARM ...]      (rows files kept by the patched harness)"""
import sys, statistics, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rows import parse
d, suite, base = sys.argv[1:4]
A = parse(f'{d}/{suite}-{base}.rows.sexp')
for arm in sys.argv[4:]:
    path = f'{d}/{suite}-{arm}.rows.sexp'
    if not os.path.exists(path):
        continue
    B = parse(path)
    both = [i for i in A if A[i]['v'].upper() == 'SOUND' and B[i]['v'].upper() == 'SOUND']
    r = sorted(A[i]['cells'] / max(1, B[i]['cells']) for i in both)
    sa = sum(A[i]['cells'] for i in both); sb = sum(B[i]['cells'] for i in both)
    q = statistics.quantiles(r, n=4)
    faster = sum(1 for x in r if x > 1.02); slower = sum(1 for x in r if x < 0.98)
    print(f'{suite:10s} {arm:14s} sound both {len(both):4d}  in sum {sa/sb:5.2f}x  median {statistics.median(r):5.2f}x  quartiles {q[0]:.2f} .. {q[2]:.2f}  faster {faster:3d}  slower {slower:3d}')
