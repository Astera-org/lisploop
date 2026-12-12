#!/usr/bin/env python3
"""What two arms would give if the scheduler ran them side by side on each task under the one budget,
the second arm taking SHARE of the steps: an estimate from two kept rows files, not a run. Each arm
ends at its own cells, with its verdict. The task ends when an arm ends with any verdict but
unsolved; an arm that ends unsolved under the budget has exhausted its routes, and the other then
runs alone. If the budget comes first the task is unsolved. Also printed: the better arm for each
task, which is the bound for any rule that chooses what is in scope.
   dovetail.py ROWSDIR SUITE BASE ARM BUDGET [SHARE ...]"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rows import parse

def kind(v):
    v = v.upper()
    return 'S' if v == 'SOUND' else 'I' if v == 'IMPOSTOR' else 'U' if v == 'UNSOLVED' else 'N'

def side_by_side(a, b, budget, share):
    """a, b: (verdict, cells). Returns (verdict, total cells)."""
    (va, ca), (vb, cb) = a, b
    ta, tb = ca / (1 - share), cb / share          # total cells at which each would end, run together
    first, second = ((va, ca, ta), (vb, cb, tb)) if ta <= tb else ((vb, cb, tb), (va, ca, ta))
    if first[2] > budget:
        return 'U', budget
    if first[0] != 'U':
        return first[0], first[2]
    # the first arm exhausted; the other has spent (first[2] - first[1]) and goes on alone
    total = first[2] + (second[1] - (first[2] - first[1]))
    if total > budget:
        return 'U', budget
    return second[0], total

def tally(rows):
    return {k: sum(1 for r in rows if r[0] == k) for k in 'SINU'}, sum(r[1] for r in rows)

if __name__ == '__main__':
    d, suite, base, arm, budget = sys.argv[1:6]; budget = int(budget)
    shares = [float(x) for x in sys.argv[6:]] or [0.5]
    A = parse(f'{d}/{suite}-{base}.rows.sexp'); B = parse(f'{d}/{suite}-{arm}.rows.sexp')
    pa = {i: (kind(A[i]['v']), A[i]['cells']) for i in A}; pb = {i: (kind(B[i]['v']), B[i]['cells']) for i in B}
    (bt, bc), (at, ac) = tally(pa.values()), tally(pb.values())
    print(f'{suite}: {base} {bt["S"]}/{bt["I"]};  {arm} {at["S"]}/{at["I"]}, {ac/bc-1:+.1%}')
    rank = {'S': 0, 'N': 1, 'I': 2, 'U': 3}
    t, c = tally([min((pa[i], pb[i]), key=lambda x: (rank[x[0]], x[1])) for i in pa])
    print(f'   the better arm for each task: {t["S"]}/{t["I"]}, {c/bc-1:+.1%}')
    for s in shares:
        t, c = tally([side_by_side(pa[i], pb[i], budget, s) for i in pa])
        print(f'   side by side, share {s:.2f}:   {t["S"]}/{t["I"]}, {c/bc-1:+.1%}')
