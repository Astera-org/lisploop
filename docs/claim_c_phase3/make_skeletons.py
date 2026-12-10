#!/usr/bin/env python3
"""Generate Suite C1 parametric HOF skeletons benchmark (make_skeletons.py).
Strictly 32 given rows and 200 held-out rows per task over a 50-operator distractor scope
(claim_c_reflection_plan.md §3 Suite C1 & §4.1 Rules 2-4; docs/claim_c_phase3/README.md §6.2):
  - `skeletons-ops.sexp`: 50 typed sequence/scalar library operators (none pre-packaging the target
    multi-access HOF skeletons).
  - `skeletons.sexp`: 120 tasks across 4 multi-access HOF traversal skeletons (adj-pair, trunc-zip,
    stride2-pair, mirror-fold) x 6 inner combiner families (comb-anchor, comb-order, comb-branch,
    comb-norm, comb-affine, comb-quad = 20 tasks/family), plus element-level :oracle-rows and
    :oracle-held over (g0, g1) for the Oracle Ceiling arm.
  - `skeletons-within-family.sexp` (2-fold stratified) & `skeletons-leave-family-out.sexp` (4-fold
    holding out unseen inner combiner families while keeping comb-anchor in training).
"""

import pathlib
import random
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]


def fmt_seq(xs):
    return "(" + " ".join(str(v) for v in xs) + ")"


def write_distractor_ops(path):
    """50 typed library operators (42 (:int (:seq :int)) -> (:seq :int) distractors + 8 scalar ops)."""
    entries = []
    # 8 scalar helpers (:int -> :int and (:int :int) -> :int)
    scalar_defs = [
        ("sc_inc", "((x0 :int))", ":int", "(+ x0 1)"),
        ("sc_dec", "((x0 :int))", ":int", "(+ x0 -1)"),
        ("sc_dbl", "((x0 :int))", ":int", "(+ x0 x0)"),
        ("sc_neg", "((x0 :int))", ":int", "(- 0 x0)"),
        ("sc_abs", "((x0 :int))", ":int", "(if (< x0 0) (- 0 x0) x0)"),
        ("sc_sq", "((x0 :int))", ":int", "(* x0 x0)"),
        ("sc_min", "((x0 :int) (x1 :int))", ":int", "(if (< x1 x0) x1 x0)"),
        ("sc_max", "((x0 :int) (x1 :int))", ":int", "(if (< x0 x1) x1 x0)"),
    ]
    for nm, params, ret, prog in scalar_defs:
        entries.append(f"(:name {nm} :params {params} :returns {ret} :program {prog} :origin :found)")

    # 18 parameterized & 24 binary sequence distractors (50 total library operators)
    for k in range(1, 10):
        entries.append(
            f"(:name sq_kadd_{k:02d} :params ((x0 :int) (x1 (:seq :int))) :returns (:seq :int) "
            f":program (scan 0 (lambda (v0 v1) (+ v1 (* x0 {k}))) x1) :origin :found)"
        )
    for k in range(1, 10):
        entries.append(
            f"(:name sq_ksub_{k:02d} :params ((x0 :int) (x1 (:seq :int))) :returns (:seq :int) "
            f":program (scan 0 (lambda (v0 v1) (- v1 (* x0 {k}))) x1) :origin :found)"
        )
    for k in range(1, 25):
        entries.append(
            f"(:name sq_bshf_{k:02d} :params ((x0 (:seq :int)) (x1 (:seq :int))) :returns (:seq :int) "
            f":program (scan 0 (lambda (v0 v1) (+ v1 (* (length x1) {k}))) x0) :origin :found)"
        )
    assert len(entries) == 50, len(entries)
    with path.open("w") as out:
        out.write(";;; Suite C1 50-operator distractor + scalar helper library.\n")
        for line in entries:
            out.write(line + "\n")


def extract_pairs(skel, inputs):
    if skel == "adj":
        (xs,) = inputs
        return [(xs[i], xs[i + 1]) for i in range(max(0, len(xs) - 1))]
    if skel == "zip2":
        xs, ys = inputs
        m = min(len(xs), len(ys))
        return [(xs[i], ys[i]) for i in range(m)]
    if skel == "pair2":
        (xs,) = inputs
        m = len(xs) // 2
        return [(xs[2 * i], xs[2 * i + 1]) for i in range(m)]
    if skel == "headrel":
        (xs,) = inputs
        return [(xs[i], xs[0]) for i in range(len(xs))]
    raise ValueError(skel)


def apply_combiner(fam, variant, a, b):
    if fam == "comb-anchor":
        return (a + b, a - b, a * b, b - a, a + b + 1)[variant % 5]
    if fam == "comb-order":
        return (max(a, b), min(a, b), max(a, -b), min(a, -b), max(a, b) + 1)[variant % 5]
    if fam == "comb-branch":
        return (
            b if a < 0 else a,
            a if b < 0 else b,
            a + b if a < b else a - b,
            -b if a < 0 else b,
            0 if a == b else a - b,
        )[variant % 5]
    if fam == "comb-norm":
        return (
            abs(a - b),
            abs(a) + abs(b),
            max(abs(a), abs(b)),
            min(abs(a), abs(b)),
            abs(a + b),
        )[variant % 5]
    if fam == "comb-affine":
        return (2 * a + b, a + 2 * b, 2 * a - b, b - 2 * a, 2 * (a + b))[variant % 5]
    if fam == "comb-quad":
        return (a * a + b, a + b * b, a * a - b, a * a + b * b, (a - b) * (a - b))[variant % 5]
    raise ValueError(fam)


def sample_inputs(rng, skel, row_idx):
    if skel == "adj":
        if row_idx == 0:
            return ([],)
        if row_idx == 1:
            return ([rng.randint(-6, 6)],)
        ln = rng.randint(2, 7)
        return ([rng.randint(-7, 7) for _ in range(ln)],)
    if skel == "zip2":
        if row_idx == 0:
            return ([], [1, -2])
        if row_idx == 1:
            return ([3, -1, 4], [])
        l1 = rng.randint(1, 7)
        l2 = rng.randint(1, 7)
        if l1 == l2 and row_idx % 2 == 0:
            l2 = max(1, (l2 % 7) + 1)
        return ([rng.randint(-7, 7) for _ in range(l1)], [rng.randint(-7, 7) for _ in range(l2)])
    if skel == "pair2":
        if row_idx == 0:
            return ([],)
        if row_idx == 1:
            return ([rng.randint(-6, 6)],)
        ln = rng.randint(2, 8)
        return ([rng.randint(-7, 7) for _ in range(ln)],)
    if skel == "headrel":
        ln = rng.randint(1, 6)
        return ([rng.randint(-5, 5) for _ in range(ln)],)
    raise ValueError(skel)


def make_task(rng, idx, skel, fam, variant):
    params = "((x0 (:seq :int)) (x1 (:seq :int)))" if skel == "zip2" else "((x0 (:seq :int)))"
    while True:
        rows_g, rows_h, orac_g, orac_h = [], [], [], []
        for rlist, olist, nrows in ((rows_g, orac_g, 32), (rows_h, orac_h, 200)):
            for r in range(nrows):
                ins = sample_inputs(rng, skel, r)
                pairs = extract_pairs(skel, ins)
                ys = [apply_combiner(fam, variant, a, b) for a, b in pairs]
                rlist.append((ins, ys))
                for a, b in pairs:
                    if len(olist) < nrows:
                        olist.append(((a, b), apply_combiner(fam, variant, a, b)))
        if len({tuple(y) for _, y in rows_g}) >= 10 and len(orac_g) >= 24 and len(orac_h) >= 100:
            break
    return {
        "name": f"c1-{skel}-{fam[5:]}-{variant}",
        "family": fam,
        "skel": skel,
        "params": params,
        "rows": rows_g,
        "held": rows_h,
        "orac_rows": orac_g,
        "orac_held": orac_h,
    }


def write_splits(split_dir, tasks):
    # 1. Within-family 2-fold split
    f0, f1 = [], []
    by_fam = {}
    for t in tasks:
        by_fam.setdefault(t["family"], []).append(t["name"])
    for fam in sorted(by_fam):
        for j, nm in enumerate(by_fam[fam]):
            (f0 if j % 2 == 0 else f1).append(nm)
    all_names = [t["name"] for t in tasks]
    with (split_dir / "skeletons-within-family.sexp").open("w") as out:
        out.write(";;; Suite C1 within-family 2-fold split (120 tasks)\n")
        for fold, test_set in ((0, set(f0)), (1, set(f1))):
            tr = " ".join(n for n in all_names if n not in test_set)
            te = " ".join(n for n in all_names if n in test_set)
            out.write(f"(:dataset skeletons :mode :within-family :fold {fold}\n :train ({tr})\n :test ({te}))\n\n")

    # 2. Leave-combiner-family-out 5-fold split (comb-anchor stays in train as shallow bootstrap;
    #    each of the 5 non-anchor combiner families is held out in full in its own fold!)
    non_anchor = ["comb-order", "comb-branch", "comb-norm", "comb-affine", "comb-quad"]
    with (split_dir / "skeletons-leave-family-out.sexp").open("w") as out:
        out.write(";;; Suite C1 leave-combiner-family-out 5-fold split (100 held-out non-anchor tasks)\n")
        for fold, held_fam in enumerate(non_anchor):
            tr = " ".join(t["name"] for t in tasks if t["family"] != held_fam)
            te = " ".join(t["name"] for t in tasks if t["family"] == held_fam)
            out.write(
                f"(:dataset skeletons :mode :leave-family-out :fold {fold} :held-families ({held_fam})\n"
                f" :train ({tr})\n :test ({te}))\n\n"
            )


def main():
    out_dir = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else ROOT / "docs/claim_c_phase3/data")
    out_dir.mkdir(parents=True, exist_ok=True)
    rng = random.Random(20261211)

    write_distractor_ops(out_dir / "skeletons-ops.sexp")

    skels = ["adj", "zip2", "pair2", "headrel"]
    fams = ["comb-anchor", "comb-order", "comb-branch", "comb-norm", "comb-affine", "comb-quad"]
    tasks = []
    idx = 0
    for sk in skels:
        for fam in fams:
            for v in range(5):
                tasks.append(make_task(rng, idx, sk, fam, v))
                idx += 1

    with (out_dir / "skeletons.sexp").open("w") as out:
        out.write(";;; Suite C1 parametric HOF skeletons benchmark (120 tasks, 32 given / 200 held-out rows).\n")
        for t in tasks:
            out.write(
                f"(:name {t['name']} :family {t['family']} :skel {t['skel']} :params {t['params']} :returns (:seq :int)\n"
            )
            out.write(
                "  :rows ("
                + " ".join(f"(({' '.join(fmt_seq(s) for s in ins)}) {fmt_seq(y)})" for ins, y in t["rows"])
                + ")\n"
            )
            out.write(
                "  :held-out ("
                + " ".join(f"(({' '.join(fmt_seq(s) for s in ins)}) {fmt_seq(y)})" for ins, y in t["held"])
                + ")\n"
            )
            out.write(
                "  :oracle-rows ("
                + " ".join(f"(({a} {b}) {y})" for (a, b), y in t["orac_rows"])
                + ")\n"
            )
            out.write(
                "  :oracle-held ("
                + " ".join(f"(({a} {b}) {y})" for (a, b), y in t["orac_held"])
                + "))\n"
            )

    write_splits(out_dir, tasks)
    print(f"Wrote 50 library ops and {len(tasks)} Suite C1 tasks (32/200 rows) to {out_dir}")


if __name__ == "__main__":
    main()
