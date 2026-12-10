#!/usr/bin/env python3
"""Generate Suite C3 dead-end route & :target nil fold/aggregate deferral benchmark (make_deadends.py).
Strictly 32 given rows and 200 held-out rows per task (claim_c_reflection_plan.md §3 Suite C3 &
§4.1 Rules 2-4; docs/claim_c_phase3/README.md §6.2 Suite C3):
  - `deadends-ops.sexp`: 6 sequence->int aggregate library operators so both :FOLD and :AGGREGATE
    (:target nil pulled-back routes) compete on every scalar/element subproblem.
  - `deadends-train.sexp` (100 tasks) & `deadends-test.sexp` (100 held-out tasks):
      * 85% non-fold tasks across 4 families (de-boundary, de-where, de-tabulate, de-select) where
        :target nil :fold and :aggregate routes are expensive dead-ends.
      * 15% genuine :fold / :aggregate tasks (de-fold) that require 100% fallback so zero sound
        tasks are lost.
"""

import pathlib
import random
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]


def fmt_seq(xs):
    return "(" + " ".join(str(v) for v in xs) + ")"


def write_agg_ops(path):
    ops = [
        ("de_ag_sum", "(fold 0 (lambda (v0 v1) (+ v0 v1)) x0)"),
        ("de_ag_alt", "(fold 0 (lambda (v0 v1) (- v1 v0)) x0)"),
        ("de_ag_sqsum", "(fold 0 (lambda (v0 v1) (+ v0 (* v1 v1))) x0)"),
        ("de_ag_cntp", "(length (where (length x0) (lambda (v0) (< 0 (at x0 v0)))))"),
        ("de_ag_cntn", "(length (where (length x0) (lambda (v0) (< (at x0 v0) 0))))"),
        ("de_ag_last", "(fold 0 (lambda (v0 v1) v1) x0)"),
    ]
    with path.open("w") as out:
        out.write(";;; Suite C3 sequence->int aggregate operators.\n")
        for nm, prog in ops:
            out.write(
                f"(:name {nm} :params ((x0 (:seq :int))) :returns :int :program {prog} :origin :found)\n"
            )


def eval_nonfold_scalar(variant, xs):
    n = len(xs)
    x0, x1 = xs[0], xs[1]
    opts = [
        x0 * x1 + n,
        x0 * x1 - n,
        x0 * n + x1,
        x1 * n - x0,
        (x0 + x1) * n,
        (x0 - x1) * n,
        x0 * x0 + x1,
        x1 * x1 - x0,
        x0 + x1 + n,
        x0 - x1 + n,
        2 * x0 + x1 - n,
        x0 - 2 * x1 + n,
    ]
    return opts[variant % len(opts)]


def eval_where_scalar(variant, xs):
    v = variant % 6
    if v == 0:
        return sum(1 for j, x in enumerate(xs) if x > j)
    if v == 1:
        return sum(1 for j, x in enumerate(xs) if x < j)
    if v == 2:
        return sum(1 for x in xs if x > 1)
    if v == 3:
        return sum(1 for x in xs if x < -1)
    if v == 4:
        return sum(1 for x in xs if x == 1)
    return sum(1 for j, x in enumerate(xs) if x == j)


def eval_tabulate_seq(variant, xs):
    n = len(xs)
    v = variant % 6
    if v == 0:
        return [xs[i] * xs[i] + i for i in range(n)]
    if v == 1:
        return [xs[i] * i + 1 for i in range(n)]
    if v == 2:
        return [xs[i] * i - 1 for i in range(n)]
    if v == 3:
        return [2 * xs[i] + i for i in range(n)]
    if v == 4:
        return [xs[i] - 2 * i for i in range(n)]
    return [xs[n - 1 - i] + 1 for i in range(n)]


def eval_select_seq(variant, xs):
    v = variant % 5
    if v == 0:
        return [x for j, x in enumerate(xs) if x > j]
    if v == 1:
        return [x for j, x in enumerate(xs) if x < j]
    if v == 2:
        return [x for x in xs if x > 1]
    if v == 3:
        return [x for x in xs if x < -1]
    return [x for j, x in enumerate(xs) if j > 1]


def eval_genuine_fold(variant, xs):
    v = variant % 5
    if v == 0:
        acc = 0
        for x in xs:
            acc = acc + x
        return acc
    if v == 1:
        acc = 1
        for x in xs:
            acc = acc * x
        return acc
    if v == 2:
        acc = 0
        for x in xs:
            acc = acc - x
        return acc
    if v == 3:
        acc = 0
        for x in xs:
            acc = x - acc
        return acc
    acc = 0
    for x in xs:
        acc = acc + x * x
    return acc


def sample_seq(rng, min_len=3, max_len=7, small_vals=False):
    ln = rng.randint(min_len, max_len)
    lo, hi = (-3, 3) if small_vals else (-7, 7)
    return [rng.randint(lo, hi) for _ in range(ln)]


def build_split(rng, prefix, count=100):
    # 85 non-fold (35 de-boundary, 15 de-where, 20 de-tabulate, 15 de-select) + 15 de-fold
    plan = (
        [("de-boundary", ":int")] * 35
        + [("de-where", ":int")] * 15
        + [("de-tabulate", "(:seq :int)")] * 20
        + [("de-select", "(:seq :int)")] * 15
        + [("de-fold", ":int")] * 15
    )
    assert len(plan) == count
    tasks = []
    for idx, (fam, ret) in enumerate(plan):
        small = fam == "de-fold" and (idx % 5 == 1)
        while True:
            rows_g, rows_h = [], []
            for rlist, nrows in ((rows_g, 32), (rows_h, 200)):
                for r in range(nrows):
                    min_l = 0 if (fam in ("de-fold", "de-where", "de-select") and r < 2) else 3
                    xs = sample_seq(rng, min_len=min_l, max_len=7, small_vals=small)
                    if fam == "de-boundary":
                        y = eval_nonfold_scalar(idx, xs)
                    elif fam == "de-where":
                        y = eval_where_scalar(idx, xs)
                    elif fam == "de-tabulate":
                        y = eval_tabulate_seq(idx, xs)
                    elif fam == "de-select":
                        y = eval_select_seq(idx, xs)
                    else:
                        y = eval_genuine_fold(idx, xs)
                    rlist.append((xs, y))
            uniq = {tuple(y) if isinstance(y, list) else y for _, y in rows_g}
            if len(uniq) >= 5:
                break
        tasks.append(
            {
                "name": f"c3-{prefix}-{idx:03d}",
                "family": fam,
                "returns": ret,
                "needs_fold": "t" if fam == "de-fold" else "nil",
                "rows": rows_g,
                "held": rows_h,
            }
        )
    return tasks


def write_tasks(path, label, tasks):
    with path.open("w") as out:
        out.write(f";;; Suite C3 {label} ({len(tasks)} tasks, 32 given / 200 held-out rows).\n")
        for t in tasks:
            fmt_y = fmt_seq if t["returns"] != ":int" else str
            out.write(
                f"(:name {t['name']} :family {t['family']} :needs-fold {t['needs_fold']} "
                f":params ((x0 (:seq :int))) :returns {t['returns']}\n"
            )
            out.write("  :rows (" + " ".join(f"(({fmt_seq(x)}) {fmt_y(y)})" for x, y in t["rows"]) + ")\n")
            out.write(
                "  :held-out (" + " ".join(f"(({fmt_seq(x)}) {fmt_y(y)})" for x, y in t["held"]) + "))\n"
            )


def main():
    out_dir = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else ROOT / "docs/claim_c_phase3/data")
    out_dir.mkdir(parents=True, exist_ok=True)
    rng = random.Random(20261212)

    write_agg_ops(out_dir / "deadends-ops.sexp")
    tr = build_split(rng, "tr", 100)
    te = build_split(rng, "te", 100)
    write_tasks(out_dir / "deadends-train.sexp", "train", tr)
    write_tasks(out_dir / "deadends-test.sexp", "test", te)
    print(f"Wrote 100 train + 100 test Suite C3 tasks (32/200 rows) to {out_dir}")


if __name__ == "__main__":
    main()
