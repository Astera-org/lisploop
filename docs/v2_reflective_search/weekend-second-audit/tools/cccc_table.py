#!/usr/bin/env python3
"""Complexity by file and by cluster, HEAD against the audited tree.

Reads the two JSON files that `cccc v2/*.lisp` writes (see ../run.sh, word
`cccc`) and prints the tables of the report's section 3.  The measure is the
repository's own (measure_complexity.sh): the mean of the cyclomatic and the
cognitive sums; a function's size is the larger of its two figures.

    cccc_table.py OUT_DIR        # reads OUT_DIR/cccc-head.json and cccc-work.json
"""
import json
import os
import sys

out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "out")

# The clusters of the report's section 3 (new kernel files only).
CLUSTERS = [
    ("Open-call search", "demand required observations obligations forest witness productions"),
    ("X5 agenda", "agenda validation retries context"),
    ("Grids and partitions", "separators coordinates positions transport"),
    ("X6", "abstraction schemes function-space bindings uniform sections transfer"),
]


def number(v):
    """cccc writes a file's figure as a number; the summary's as {sum, max}."""
    return v["sum"] if isinstance(v, dict) else v


def load(tag):
    with open(os.path.join(out, f"cccc-{tag}.json")) as f:
        j = json.load(f)
    files = {}
    for entry in j["files"]:
        flat = []

        def walk(fn):
            flat.append(fn)
            for child in fn.get("children", []):
                walk(child)

        for fn in entry["functions"]:
            walk(fn)
        files[os.path.basename(entry["path"])[:-len(".lisp")]] = {
            "points": (number(entry["cognitive"]) + number(entry["cyclomatic"])) / 2,
            "top": entry["functions"], "all": flat}
    return j["summary"], files


def main():
    (sh, head), (sw, work) = load("head"), load("work")
    for tag, s in (("HEAD", sh), ("tree", sw)):
        mean = round((s["cyclomatic"]["sum"] + s["cognitive"]["sum"]) / 2)
        print(f"{tag:5s} files {s['file_count']:3d}  functions {s['function_count']:5d}  "
              f"cyclomatic {s['cyclomatic']['sum']:5d}  cognitive {s['cognitive']['sum']:5d}  "
              f"mean_sum {mean:5d}  max {max(s['cyclomatic']['max'], s['cognitive']['max'])}")

    print("\nBy file (points; functions as top-level forms that cccc counts)")
    print(f"{'file':16s} {'HEAD':>6s} {'tree':>6s} {'delta':>6s} {'fn HEAD':>8s} {'fn tree':>8s}")
    rows = []
    for name, w in work.items():
        h = head.get(name)
        rows.append((w["points"] - (h["points"] if h else 0), name, h, w))
    new = old = 0.0
    for delta, name, h, w in sorted(rows, key=lambda r: (-r[0], r[1])):
        print(f"{name:16s} {h['points'] if h else 0:6.0f} {w['points']:6.0f} {delta:+6.0f} "
              f"{len(h['top']) if h else 0:8d} {len(w['top']):8d}")
        if h:
            old += delta
        else:
            new += w["points"]
    print(f"new files {new:.1f}   growth in files that existed {old:.1f}   total {new + old:.1f}")

    print("\nBy cluster (new files)")
    for label, names in CLUSTERS:
        names = names.split()
        missing = [n for n in names if n not in work]
        assert not missing, missing
        print(f"{label:22s} {sum(work[n]['points'] for n in names):7.1f}   {' '.join(names)}")
    clustered = {n for _, names in CLUSTERS for n in names.split()}
    stray = sorted(n for n in work if n not in head and n not in clustered)
    print("new files in no cluster:", stray or "none")

    print("\nFunctions near the limit of 25 (larger of the two figures, nested forms included)")
    for tag, files in (("HEAD", head), ("tree", work)):
        sizes = [max(fn["cognitive"], fn["cyclomatic"]) for f in files.values() for fn in f["all"]]
        print(f"{tag:5s} forms {len(sizes):5d}   at 20 or more {sum(s >= 20 for s in sizes):3d}   "
              f"at 22 or more {sum(s >= 22 for s in sizes):3d}   at exactly 25 {sum(s == 25 for s in sizes):3d}   "
              f"above 25 {sum(s > 25 for s in sizes):3d}")
    at25 = sorted((name, fn["name"]) for name, f in work.items() for fn in f["all"]
                  if max(fn["cognitive"], fn["cyclomatic"]) == 25)
    print("at exactly 25 in the tree:", ", ".join(f"{fn} ({name})" for name, fn in at25))


if __name__ == "__main__":
    main()
