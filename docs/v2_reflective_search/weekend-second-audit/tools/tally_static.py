#!/usr/bin/env python3
"""Independent tally of the X5 static-control arms (report, section 5.1).

The arms were run by the X5 sub-agent (../agents/x5/static.lisp and
static-work.lisp): the 480 held-out X5 service tasks at 5,000,000 cells each,
with a plain library in scope and no agenda.  Each arm left a TSV with one row
per task (columns include `verdict` and `search`).  This counts verdicts and
search cells per arm without using the sub-agent's own summary script.

    tally_static.py DIR          # DIR holds the *.tsv files (default ../agents/x5/static)
"""
import collections
import csv
import glob
import os
import sys

here = os.path.dirname(os.path.abspath(__file__))
folder = sys.argv[1] if len(sys.argv) > 1 else os.path.join(here, "..", "agents", "x5", "static")

print(f"{'arm':28s} {'tasks':>5s} {'checked':>8s} {'wrong':>6s} {'other':>6s} {'search cells':>16s}")
for path in sorted(glob.glob(os.path.join(folder, "*.tsv"))):
    verdicts = collections.Counter()
    cells = 0
    with open(path) as f:
        for row in csv.DictReader(f, delimiter="\t"):
            verdicts[row["verdict"]] += 1
            cells += int(row["search"])
    n = sum(verdicts.values())
    # The scorer's verdict names: a checked answer passed the held-out rows, a wrong one failed them.
    checked = sum(v for k, v in verdicts.items() if k in ("checked", "sound", "correct"))
    wrong = sum(v for k, v in verdicts.items() if k in ("wrong", "impostor"))
    print(f"{os.path.basename(path)[:-4]:28s} {n:5d} {checked:8d} {wrong:6d} {n - checked - wrong:6d} {cells:16,d}"
          f"   {dict(verdicts)}")
