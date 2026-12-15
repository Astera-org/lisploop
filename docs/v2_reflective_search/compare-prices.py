"""Compare the standalone price search and the integrated kernel."""
import csv
import lzma
import re
from pathlib import Path
import runpy
import sys

here = Path(__file__).resolve().parent
module = runpy.run_path(str(here / "scheme-summary.py"))


def table(path):
    with path.open() as f:
        return list(csv.DictReader(f, delimiter="\t"))


def sources(folder, records):
    # The Lisp scorer activates each signature in order of first
    # appearance. Recover each transient ordinal through that actual log.
    tables = {}
    with lzma.open(folder / "setup.txt.xz", "rt") as f:
        for row in csv.reader(f, delimiter="\t"):
            if row[4] == "specialize":
                key = row[0], row[3]
                tables.setdefault(key, []).append({
                    pair.split("=")[0]: pair.split("=")[-1] for pair in row[7].split(",") if pair
                })
    maps, out = {}, {}
    for k, r in records.items():
        group, kinds = k[:2], (r["input"], r["output"])
        seen = maps.setdefault(group, {})
        if kinds not in seen:
            seen[kinds] = tables[group][len(seen)]
        names = seen[kinds]
        assert len(names) == int(r["names"])
        out[k] = re.sub(r"\b(?:specialized|element)_\d+\b", lambda m: names[m[0]], r["program"])
    assert all(len(v) == len(tables[k]) for k, v in maps.items())
    return out


def indexed(path):
    return {(r["mode"], r["ground"], r["id"]): r for r in module["comparable"](path)}


check, pilot, live = map(Path, sys.argv[1:])
p, q = table(check / "joint.tsv"), table(check / "live.tsv")
assert len(p) == len(q) == 17
for x, y in zip(p, q):
    for k in x.keys() - {"selection-cost", "typing", "wider"}:
        assert x[k] == y[k], (x["key"], k)
    assert sorted(x["wider"].split(",")) == sorted(y["wider"].split(","))
print("Matched all 17 prices, application counts, chosen definitions and sets of type variants.")

a, b = indexed(pilot), indexed(live)
assert a.keys() == b.keys() and len(a) == 8*4*332
for field in ("names", "status", "winner", "checked", "wrong", "charged", "program"):
    changes = sum(a[i][field] != b[i][field] for i in a)
    print(f"{field} changed {changes} / {len(a)}")
aa, bb = sources(pilot, a), sources(live, b)
print("Programs changed after resolving source names", sum(aa[k] != bb[k] for k in a))
for folder in (pilot, live):
    rows = table(folder / "summary.tsv")
    print("Setup + extraction", sum(int(r["activation"]) + int(r["setup"]) for r in rows))
    print("Search and verification", sum(int(r["charged"]) for r in rows))
