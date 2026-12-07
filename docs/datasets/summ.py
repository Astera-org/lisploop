"""summ.py RESULT-FILE [group-regex]: verdict counts and cells, in all and by group (default: the
second field of each line)."""
import re
import sys
from collections import defaultdict

path = sys.argv[1]
pattern = sys.argv[2] if len(sys.argv) > 2 else None
groups = defaultdict(lambda: defaultdict(int))
cells = defaultdict(int)
solved_cells = defaultdict(list)
for line in open(path):
    head = line.split(" | ")[0].split()
    name, group, verdict, work = head[0], head[1], head[2], int(head[3])
    if pattern:
        m = re.search(pattern, name)
        group = m.group(1) if m else "-"
    v = {"underdetermined-with-a-fit": "undet", "underdetermined": "undet"}.get(verdict, verdict)
    for g in (group, "all"):
        groups[g][v] += 1
        cells[g] += work
        if v == "sound":
            solved_cells[g].append(work)
print("%-8s %5s %6s %6s %6s %8s %15s %12s" % ("group", "n", "sound", "impost", "undet", "unsolved", "cells", "median sound"))
for g in sorted(groups):
    c = groups[g]
    s = sorted(solved_cells[g])
    print("%-8s %5d %6d %6d %6d %8d %15s %12s" % (
        g, sum(c.values()), c["sound"], c["impostor"], c["undet"], c["unsolved"],
        format(cells[g], ","), format(s[len(s) // 2], ",") if s else "-"))
