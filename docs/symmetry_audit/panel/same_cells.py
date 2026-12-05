"""Are two outputs of a gate the same but for their times?

    python3 docs/symmetry_audit/panel/same_cells.py OLD NEW

Every number that has a decimal point is taken for a time and set aside, and the rest of each
line is compared. Cells and verdicts are whole numbers and words, so they are compared. It
prints the lines that differ, or says that there are none.
"""
import re
import sys


def lines(path):
    return [re.sub(r"\d+\.\d+", "T", line.rstrip()) for line in open(path)]


old, new = lines(sys.argv[1]), lines(sys.argv[2])
differ = [(a, b) for a, b in zip(old, new) if a != b]
if len(old) != len(new):
    print(f"{len(old)} lines and {len(new)} lines")
for a, b in differ:
    print("-", a)
    print("+", b)
if not differ and len(old) == len(new):
    print(f"the same but for times: {len(new)} lines")
