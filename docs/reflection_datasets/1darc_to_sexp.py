#!/usr/bin/env python3
"""Convert the 18 families of 1D-ARC (Xu, Khalil & Sanner 2024; 50 tasks per family = 900 tasks)
into a v2 task file (1darc-900.sexp). No ARC-specific primitives or scaffolding are added: each
1D row is passed as a plain (:seq :int) -> (:seq :int) task.

    python3 -I 1darc_to_sexp.py DATASET-DIR OUT.sexp
"""
import glob
import json
import os
import re
import sys

dataset_dir, out_path = sys.argv[1], sys.argv[2]


def natural_key(path):
    base = os.path.splitext(os.path.basename(path))[0]
    m = re.search(r"_(\d+)$", base)
    return (int(m.group(1)) if m else 10**9, base)


def seq_sexp(row):
    # 1D-ARC stores 1xW grids as [[c0, c1, ...]]
    vec = row[0] if (isinstance(row, list) and len(row) == 1 and isinstance(row[0], list)) else row
    return "(" + " ".join(str(int(x)) for x in vec) + ")"


families = sorted(d for d in os.listdir(dataset_dir) if os.path.isdir(os.path.join(dataset_dir, d)))
written = 0
with open(out_path, "w") as out:
    for fam in families:
        jfiles = sorted(glob.glob(os.path.join(dataset_dir, fam, "*.json")), key=natural_key)[:50]
        for jf in jfiles:
            d = json.load(open(jf))
            tname = os.path.splitext(os.path.basename(jf))[0].replace("_", "-")
            train = ["((%s) %s)" % (seq_sexp(e["input"]), seq_sexp(e["output"])) for e in d["train"]]
            held = ["((%s) %s)" % (seq_sexp(e["input"]), seq_sexp(e["output"])) for e in d["test"]]
            out.write("(:name %s :family %s\n  :params ((x0 (:seq :int)))\n  :returns (:seq :int)\n" % (
                tname, fam.replace("_", "-")))
            out.write("  :rows (%s)\n  :held-out (%s))\n" % (
                "\n     ".join(train), "\n     ".join(held)))
            written += 1

print(f"1D-ARC written: {written} tasks across {len(families)} families -> {out_path}")
