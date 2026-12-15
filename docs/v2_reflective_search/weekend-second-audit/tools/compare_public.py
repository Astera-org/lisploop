#!/usr/bin/env python3
"""Task-by-task comparison of the public gate on HEAD and on the audited tree.

The gate (v2/gates/public.lisp) leaves one row per task in
gates/results/public-SET.txt: name, tag, verdict, cells, then ` | `-separated
fields of which the third is the program.  This reads those rows from the two
frozen copies that ../run.sh makes and prints, per set, how many tasks are
identical, how many changed verdict, how many kept the verdict with another
program, and how many changed in cells only (report, section 4.1).

    compare_public.py WORK       # WORK/head/v2 and WORK/work/v2, after `run.sh public`
"""
import collections
import sys

work_dir = sys.argv[1]
SETS = ("lf250", "eclist", "sygus", "1darc")


def rows(copy, name):
    out = {}
    with open(f"{work_dir}/{copy}/v2/gates/results/public-{name}.txt") as f:
        for line in f:
            parts = line.rstrip("\n").split(" | ")
            head = parts[0].split()
            if len(head) < 4:
                continue
            out[head[0]] = (head[2], int(head[3]), parts[2] if len(parts) > 2 else "")
    return out


total = collections.Counter()
for name in SETS:
    h, w = rows("head", name), rows("work", name)
    assert h.keys() == w.keys(), name
    c = collections.Counter()
    moves = collections.Counter()
    for task, a in h.items():
        b = w[task]
        c["cells head"] += a[1]
        c["cells tree"] += b[1]
        if a == b:
            c["identical"] += 1
        elif a[0] != b[0]:
            c["verdict moved"] += 1
            moves[(a[0], b[0])] += 1
        elif a[2] != b[2]:
            c["same verdict, other program"] += 1
        else:
            c["cells only"] += 1
    c["tasks"] = len(h)
    total.update(c)
    print(f"{name:7s} tasks {c['tasks']:4d}  identical {c['identical']:4d}  verdict moved {c['verdict moved']:2d}  "
          f"same verdict other program {c['same verdict, other program']:2d}  cells only {c['cells only']:4d}  "
          f"cells {c['cells head']:,} -> {c['cells tree']:,} ({c['cells tree'] / c['cells head'] - 1:+.2%})")
    for (a, b), n in moves.most_common():
        print(f"          {a} -> {b}: {n}")
print(f"{'all':7s} tasks {total['tasks']:4d}  identical {total['identical']:4d}  verdict moved {total['verdict moved']:2d}  "
      f"same verdict other program {total['same verdict, other program']:2d}  cells only {total['cells only']:4d}  "
      f"cells {total['cells head']:,} -> {total['cells tree']:,} ({total['cells tree'] / total['cells head'] - 1:+.2%})")
