#!/usr/bin/env python3
"""How many tasks have two given rows of which one's first input is a non-empty proper prefix, or
suffix, of the other's? Such a pair would show a fold's accumulator (plan_v2c section 7.3, 4).
  prefix_rows.py TASKS-DIR"""
import re, sys
def forms(path):
    toks = re.findall(r'\(|\)|"[^"]*"|[^\s()]+', open(path).read()); pos = 0; out = []
    def rd():
        nonlocal pos
        t = toks[pos]; pos += 1
        if t != '(': return t
        xs = []
        while toks[pos] != ')': xs.append(rd())
        pos += 1; return xs
    while pos < len(toks): out.append(rd())
    return out
for name in ['lf250', 'eclist', 'sygus', '1darc']:
    n = pre = suf = emp = 0
    for f in forms(f'{sys.argv[1]}/{name}.sexp'):
        d = dict(zip(f[0::2], f[1::2])); rows = d[':rows']
        firsts = [tuple(map(str, r[0][0])) if isinstance(r[0][0], list) else None for r in rows]
        if any(x is None for x in firsts): continue
        n += 1
        p = any(a != b and 0 < len(a) < len(b) and b[:len(a)] == a for a in firsts for b in firsts)
        e = any(len(a) == 0 for a in firsts); emp += e
        s = any(a != b and 0 < len(a) < len(b) and b[-len(a):] == a for a in firsts for b in firsts)
        pre += p; suf += s
    print(f"{name}: {n} tasks whose first input is a sequence; a row's input is a non-empty proper prefix of another's in {pre}, a suffix in {suf}; an empty input among the rows in {emp}")
