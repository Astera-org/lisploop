#!/usr/bin/env python3
"""Experiment U: what the accepted programs of the public records share, as closed pieces and as
patterns with holes (anti-unification of pairs of sub-terms from different tasks).

  au_census.py RECORD-DIR

A learner takes the 24 patterns with the largest (tasks they occur in) x (operators a call saves)
from one group of programs and the other group is rewritten with them, largest first. Reported:
the share of the other group's programs in which some pattern occurs, and the share of their
operators that the calls save. 'Closed' allows no hole; 'holes' allows up to three."""
import re, sys, itertools, collections

def parse(s):
    toks = re.findall(r'\(|\)|[^\s()]+', s); pos = 0
    def rd():
        nonlocal pos
        t = toks[pos]; pos += 1
        if t != '(': return t
        out = []
        while toks[pos] != ')': out.append(rd())
        pos += 1
        if out and out[0] == 'lambda': return ('lambda', out[2])     # the binder adds nothing
        return tuple(out)
    return rd()

def load(path):
    out = []
    for line in open(path):
        m = re.match(r'\(:name (\S+) :family (\S+) :verdict :sound .*:program "(.*)"\)\s*$', line)
        if m: out.append((m.group(1), m.group(2), parse(m.group(3))))
    return out

def ops(t):
    if not isinstance(t, tuple): return 0
    if t[0] == 'lambda': return ops(t[1])
    return 1 + sum(ops(a) for a in t[1:])

def subterms(t, acc):
    if isinstance(t, tuple):
        if t[0] != 'lambda': acc.append(t)
        for a in t[1:]: subterms(a, acc)
    return acc

def au(a, b, table):
    if a == b: return a
    if isinstance(a, tuple) and isinstance(b, tuple) and a[0] == b[0] and len(a) == len(b):
        return (a[0],) + tuple(au(x, y, table) for x, y in zip(a[1:], b[1:]))
    return table.setdefault((a, b), f'?{len(table)}')

def holes(p, acc=None):
    acc = set() if acc is None else acc
    if isinstance(p, tuple):
        for a in p[1:]: holes(a, acc)
    elif isinstance(p, str) and p.startswith('?'): acc.add(p)
    return acc

def match(p, t, b):
    if isinstance(p, str) and p.startswith('?'):
        if p in b: return b if b[p] == t else None
        b = dict(b); b[p] = t; return b
    if isinstance(p, tuple):
        if not (isinstance(t, tuple) and t[0] == p[0] and len(t) == len(p)): return None
        for x, y in zip(p[1:], t[1:]):
            b = match(x, y, b)
            if b is None: return None
        return b
    return b if p == t else None

def occurs(p, t):
    return any(match(p, s, {}) is not None for s in subterms(t, []))

def learn(programs, max_holes, keep=24):
    subs = [(i, s) for i, (_, _, t) in enumerate(programs) for s in set(subterms(t, []))]
    by_head = collections.defaultdict(list)
    for i, s in subs: by_head[(s[0], len(s))].append((i, s))
    cands = set()
    for group in by_head.values():
        for (i, a), (j, b) in itertools.combinations(group, 2):
            if i == j: continue
            p = au(a, b, {})
            if isinstance(p, tuple) and ops(p) >= 2 and len(holes(p)) <= max_holes: cands.add(p)
    scored = []
    for p in cands:
        n = sum(1 for _, _, t in programs if occurs(p, t))
        if n >= 2: scored.append((n * (ops(p) - 1), n, p))
    scored.sort(key=lambda x: (-x[0], str(x[2])))
    return [p for _, _, p in scored[:keep]], len(cands)

def rewrite_saving(t, patterns):
    """Operators saved in T when each occurrence of a pattern, largest first, becomes one call."""
    if not isinstance(t, tuple): return 0
    if t[0] == 'lambda': return rewrite_saving(t[1], patterns)
    for p in patterns:
        b = match(p, t, {})
        if b is not None:
            return ops(p) - 1 + sum(rewrite_saving(v, patterns) for v in b.values())
    return sum(rewrite_saving(a, patterns) for a in t[1:])

def score(patterns, programs):
    patterns = sorted(patterns, key=lambda p: -ops(p))
    hit = sum(1 for _, _, t in programs if any(occurs(p, t) for p in patterns))
    saved = sum(rewrite_saving(t, patterns) for _, _, t in programs)
    total = sum(ops(t) for _, _, t in programs)
    return 100 * hit / len(programs), 100 * saved / total

d = sys.argv[1]
sets = {n: load(f'{d}/{n}-record.sexp') for n in ['lf250', 'eclist', 'sygus', '1darc']}
for n, ps in sets.items():
    print(f"{n}: {len(ps)} sound programs, {len(set(p for _, _, p in ps))} distinct, {sum(ops(t) for _, _, t in ps)/len(ps):.1f} operators on the mean")
pairs = []
for n, ps in sets.items():
    pairs.append((f'{n}, even places -> odd places', ps[0::2], ps[1::2]))
pairs += [('lf250 -> eclist', sets['lf250'], sets['eclist']), ('eclist -> lf250', sets['eclist'], sets['lf250']),
          ('lf250 + eclist -> 1darc', sets['lf250'] + sets['eclist'], sets['1darc']),
          ('lf250 + eclist -> sygus', sets['lf250'] + sets['eclist'], sets['sygus'])]
print(f"\n{'learned on -> scored on':34s} {'closed: occurs / saves':>24s} {'holes: occurs / saves':>24s}   candidates")
shown = {}
for label, a, b in pairs:
    row = []
    for mh in (0, 3):
        pats, nc = learn(a, mh)
        row.append((score(pats, b), nc)); shown[(label, mh)] = pats
    print(f"{label:34s} {row[0][0][0]:10.0f}% / {row[0][0][1]:4.1f}%   {row[1][0][0]:10.0f}% / {row[1][0][1]:4.1f}%     {row[0][1]} / {row[1][1]}")
def show(p):
    return p if isinstance(p, str) else ('(lambda ' + show(p[1]) + ')' if p[0] == 'lambda' else '(' + ' '.join(show(a) for a in p) + ')')
for key in [('lf250 -> eclist', 3), ('eclist -> lf250', 3)]:
    print(f"\nthe first 10 patterns with holes, {key[0]}:")
    for p in shown[key][:10]: print('  ', show(p))
