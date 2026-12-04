"""How many rows the tasks of each family of the panel are given, in each half.

    python3 docs/symmetry_audit/panel/rows.py [TASK-FILE]

The task file is v2/gates/results/tasks/symmetry.sexp unless another is named. For each family
it prints the tasks of the held-out half and of the kept half, with the fewest, the mean and
the most rows of a task, and how many held-out rows a task is scored on.
"""
import os
import re
import sys
from collections import OrderedDict

HERE = os.path.dirname(os.path.abspath(__file__))
DEFAULT = os.path.join(HERE, "..", "..", "..", "v2", "gates", "results", "tasks", "symmetry.sexp")


def elements(text, start):
    """The number of elements of the list that opens at text[start]."""
    depth, count = 0, 0
    for ch in text[start:]:
        if ch == "(":
            depth += 1
            if depth == 2:
                count += 1
        elif ch == ")":
            depth -= 1
            if depth == 0:
                return count
    raise ValueError("a list is not closed")


def main():
    text = open(sys.argv[1] if len(sys.argv) > 1 else DEFAULT).read()
    by = OrderedDict()
    for form in re.split(r"\n(?=\(:name )", text):
        if not form.startswith("(:name"):
            continue
        family = re.search(r":family :?(\S+)", form).group(1)
        held = re.search(r":held (\S+)", form).group(1) != "nil"
        rows = elements(form, form.index("(", form.index(":rows")))
        scored = elements(form, form.index("(", form.index(":held-out")))
        by.setdefault((family, held), []).append((rows, scored))
    print(f"{'family':18} {'half':9} {'tasks':>5}  {'rows: least':>11} {'mean':>6} {'most':>5}"
          f"  {'held-out rows':>13}")
    for (family, held), counts in by.items():
        rows = [r for r, _ in counts]
        scored = sorted({s for _, s in counts})
        print(f"{family:18} {'held-out' if held else 'kept':9} {len(rows):>5}  "
              f"{min(rows):>11} {sum(rows) / len(rows):>6.1f} {max(rows):>5}"
              f"  {'/'.join(str(s) for s in scored):>13}")


main()
