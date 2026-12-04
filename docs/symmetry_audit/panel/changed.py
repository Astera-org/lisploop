"""Which tasks differ between two copies of the panel's task file, by family.

    python3 docs/symmetry_audit/panel/changed.py OLD NEW
"""
import re
import sys
from collections import Counter


def forms(path):
    text = open(path).read()
    out = {}
    for form in re.split(r"\n(?=\(:name )", text):
        if form.startswith("(:name"):
            name = re.search(r":name (\S+)", form).group(1)
            family = re.search(r":family :?(\S+)", form).group(1)
            out[name] = (family, form)
    return out


old, new = forms(sys.argv[1]), forms(sys.argv[2])
print(len(old), "tasks before,", len(new), "after; same names:", list(old) == list(new))
changed = Counter(new[n][0] for n in new if n in old and old[n][1] != new[n][1])
print("tasks that differ, by family:", dict(changed) or "none")
ties = Counter()
for name, (family, form) in new.items():
    if family in ("fold", "branch"):
        rows = re.search(r":rows \((.*?)\)\s*:held-out", form, re.S).group(1)
        tie = any(m.group(1) == m.group(2)
                  for m in re.finditer(r"\(\((-?\d+) (-?\d+)(?: -?\d+)?\) -?\d+\)", rows))
        ties[(family, tie)] += 1
print("tasks of two or three integer inputs with a given row that has x0 = x1:", dict(ties))
