#!/usr/bin/env python3
"""Generate deterministic multi-route 51-operator lifted library tasks for Gate X7
(docs/plan_v2c.md §7.4, §11.2 X7; v2/README.md 'To decide before reflection is built further' #1).

Usage:
    python3 gates/make-x7-tasks.py OUTPUT-DIRECTORY

Writes two task files under OUTPUT-DIRECTORY from fixed seeds, using ONLY I/O rows (the kernel is
never shown :made-from):
  1. x7-lifted.sexp  120 tasks across 12 distinct multi-route families (10 tasks/family, 10 given
                     rows + 100 held-out rows), evaluated with all 51 functions of gates/library.sexp
                     in scope under 6-fold leave-whole-family-out splits. Unlike flat X4 (where
                     :leaf wins ~96% of tasks), tasks span :tabulate, :skeleton, :aggregate,
                     :aligned/:select, :where, :scan, prefix-:fold, and distractor-heavy :leaf.
  2. x7-replay.sexp  24 tasks (12 train + 12 held-out tasks with fresh input draws, renamed
                     parameters, and shared quotient/subspace sub-problems) serving as the direct
                     positive control for Step-1 :replay and cross-task :memo under ablation.
"""

import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True


def lisp_val(v):
    if isinstance(v, tuple):
        return "(" + " ".join(lisp_val(x) for x in v) + ")"
    return str(v)


def draw_seq(rng, lo_len=0, hi_len=6, lo=-6, hi=6):
    n = rng.randint(lo_len, hi_len)
    return tuple(rng.randint(lo, hi) for _ in range(n))


def make_1seq_inputs(rng, n_rows=10, allow_empty=True):
    rows = []
    if allow_empty:
        rows.append(((),))
        rows.append(((rng.randint(-5, 5),),))
    while len(rows) < n_rows:
        s = draw_seq(rng, 2, 6, -6, 6)
        if s not in [r[0] for r in rows]:
            rows.append((s,))
    return rows


def make_prefix_1seq_inputs(rng):
    """12 rows containing prefix chains (), (a), (a,b), (a,b,c) across 3 random base sequences."""
    rows = [((),)]
    for _ in range(3):
        base = tuple(rng.choice([-4, -3, -2, -1, 1, 2, 3, 4, 5]) for _ in range(4))
        for k in range(1, 5):
            cand = (base[:k],)
            if cand not in rows:
                rows.append(cand)
    return rows[:12]


def make_2seq_inputs(rng, n_rows=10):
    rows = [((rng.randint(-4, 4),), (rng.randint(-4, 4),))]
    while len(rows) < n_rows:
        a = draw_seq(rng, 2, 6, -6, 6)
        b = draw_seq(rng, 2, 6, -6, 6)
        rows.append((a, b))
    return rows


def nondegenerate_rows(rows):
    outs = [y for _, y in rows]
    if len({lisp_val(y) for y in outs}) < 3:
        return False
    arity = len(rows[0][0])
    for k in range(arity):
        if all(args[k] == y for args, y in rows):
            return False
    return True


def emit_task(out, name, family, params, ret_type, made_from, train_rows, held_rows):
    p_str = " ".join(f"({p} {tp})" for p, tp in params)
    out.write(f"(:name {name} :family {family}\n")
    out.write(f"  :params ({p_str}) :returns {ret_type}\n")
    out.write(f"  :made-from \"{made_from}\"\n")
    out.write("  :rows (")
    out.write(
        "\n    ".join(
            f"(({' '.join(lisp_val(a) for a in args)}) {lisp_val(y)})"
            for args, y in train_rows
        )
    )
    out.write(")\n  :held-out (")
    out.write(
        "\n    ".join(
            f"(({' '.join(lisp_val(a) for a in args)}) {lisp_val(y)})"
            for args, y in held_rows
        )
    )
    out.write("))\n")


def build_lifted_specs():
    """Return 120 (family, short_id, params, ret_type, desc, fn, input_mode) specs across 12 families."""
    specs = []

    # 1. Pointwise unary lifted expressions (L -> L)
    pw_fns = [
        ("sq_plus1", "x^2 + 1", lambda xs: tuple(x * x + 1 for x in xs)),
        ("sq_minus1", "x^2 - 1", lambda xs: tuple(x * x - 1 for x in xs)),
        ("dbl_plus1", "2*x + 1", lambda xs: tuple(2 * x + 1 for x in xs)),
        ("dbl_minus1", "2*x - 1", lambda xs: tuple(2 * x - 1 for x in xs)),
        ("neg_sq", "-x^2", lambda xs: tuple(-(x * x) for x in xs)),
        ("abs_plus1", "|x| + 1", lambda xs: tuple(abs(x) + 1 for x in xs)),
        ("abs_dbl", "2*|x|", lambda xs: tuple(2 * abs(x) for x in xs)),
        ("inc_sq", "(x+1)^2", lambda xs: tuple((x + 1) ** 2 for x in xs)),
        ("dec_sq", "(x-1)^2", lambda xs: tuple((x - 1) ** 2 for x in xs)),
        ("quad_x", "x^2 + x", lambda xs: tuple(x * x + x for x in xs)),
    ]
    for sid, desc, fn in pw_fns:
        specs.append(("fam-pointwise", sid, [("x0", "(:seq :int)")], "(:seq :int)", desc, lambda a, f=fn: f(a[0]), "1seq"))

    # 2. Adjacent-pair lifted combinators (L -> L, length max(0, n-1))
    adj_fns = [
        ("adj_max", "max(xs[i], xs[i+1])", lambda xs: tuple(max(xs[i], xs[i + 1]) for i in range(max(0, len(xs) - 1)))),
        ("adj_min", "min(xs[i], xs[i+1])", lambda xs: tuple(min(xs[i], xs[i + 1]) for i in range(max(0, len(xs) - 1)))),
        ("adj_sum_inc", "xs[i] + xs[i+1] + 1", lambda xs: tuple(xs[i] + xs[i + 1] + 1 for i in range(max(0, len(xs) - 1)))),
        ("adj_diff_prev", "xs[i] - xs[i+1]", lambda xs: tuple(xs[i] - xs[i + 1] for i in range(max(0, len(xs) - 1)))),
        ("adj_dbl_left", "2*xs[i] + xs[i+1]", lambda xs: tuple(2 * xs[i] + xs[i + 1] for i in range(max(0, len(xs) - 1)))),
        ("adj_dbl_right", "xs[i] + 2*xs[i+1]", lambda xs: tuple(xs[i] + 2 * xs[i + 1] for i in range(max(0, len(xs) - 1)))),
        ("adj_sq_sum", "xs[i]^2 + xs[i+1]", lambda xs: tuple(xs[i] ** 2 + xs[i + 1] for i in range(max(0, len(xs) - 1)))),
        ("adj_sum_sq", "xs[i] + xs[i+1]^2", lambda xs: tuple(xs[i] + xs[i + 1] ** 2 for i in range(max(0, len(xs) - 1)))),
        ("adj_abs_sum", "|xs[i]| + |xs[i+1]|", lambda xs: tuple(abs(xs[i]) + abs(xs[i + 1]) for i in range(max(0, len(xs) - 1)))),
        ("adj_prod_inc", "xs[i]*xs[i+1] + 1", lambda xs: tuple(xs[i] * xs[i + 1] + 1 for i in range(max(0, len(xs) - 1)))),
    ]
    for sid, desc, fn in adj_fns:
        specs.append(("fam-adj-pair", sid, [("x0", "(:seq :int)")], "(:seq :int)", desc, lambda a, f=fn: f(a[0]), "1seq"))

    # 3. Half-length stride-2 pair combinators (L -> L, length n // 2)
    st2_fns = [
        ("pair_sum", "xs[2i] + xs[2i+1]", lambda xs: tuple(xs[2 * i] + xs[2 * i + 1] for i in range(len(xs) // 2))),
        ("pair_diff", "xs[2i] - xs[2i+1]", lambda xs: tuple(xs[2 * i] - xs[2 * i + 1] for i in range(len(xs) // 2))),
        ("pair_rsub", "xs[2i+1] - xs[2i]", lambda xs: tuple(xs[2 * i + 1] - xs[2 * i] for i in range(len(xs) // 2))),
        ("pair_prod", "xs[2i] * xs[2i+1]", lambda xs: tuple(xs[2 * i] * xs[2 * i + 1] for i in range(len(xs) // 2))),
        ("pair_max", "max(xs[2i], xs[2i+1])", lambda xs: tuple(max(xs[2 * i], xs[2 * i + 1]) for i in range(len(xs) // 2))),
        ("pair_min", "min(xs[2i], xs[2i+1])", lambda xs: tuple(min(xs[2 * i], xs[2 * i + 1]) for i in range(len(xs) // 2))),
        ("odd_inc", "xs[2i+1] + 1", lambda xs: tuple(xs[2 * i + 1] + 1 for i in range(len(xs) // 2))),
        ("odd_dbl", "2 * xs[2i+1]", lambda xs: tuple(2 * xs[2 * i + 1] for i in range(len(xs) // 2))),
        ("odd_sq", "xs[2i+1]^2", lambda xs: tuple(xs[2 * i + 1] ** 2 for i in range(len(xs) // 2))),
        ("odd_neg", "-xs[2i+1]", lambda xs: tuple(-xs[2 * i + 1] for i in range(len(xs) // 2))),
    ]
    for sid, desc, fn in st2_fns:
        specs.append(("fam-stride2", sid, [("x0", "(:seq :int)")], "(:seq :int)", desc, lambda a, f=fn: f(a[0]), "1seq"))

    # 4. Two-sequence truncating zip combinators (L x L -> L)
    zip_fns = [
        ("z_max", "zip max(a, b)", lambda a, b: tuple(max(x, y) for x, y in zip(a, b))),
        ("z_min", "zip min(a, b)", lambda a, b: tuple(min(x, y) for x, y in zip(a, b))),
        ("z_2a_b", "zip 2a + b", lambda a, b: tuple(2 * x + y for x, y in zip(a, b))),
        ("z_a_2b", "zip a + 2b", lambda a, b: tuple(x + 2 * y for x, y in zip(a, b))),
        ("z_2a_sub_b", "zip 2a - b", lambda a, b: tuple(2 * x - y for x, y in zip(a, b))),
        ("z_sqa_b", "zip a^2 + b", lambda a, b: tuple(x * x + y for x, y in zip(a, b))),
        ("z_a_sqb", "zip a + b^2", lambda a, b: tuple(x + y * y for x, y in zip(a, b))),
        ("z_sum_inc", "zip a + b + 1", lambda a, b: tuple(x + y + 1 for x, y in zip(a, b))),
        ("z_prod_inc", "zip a*b + 1", lambda a, b: tuple(x * y + 1 for x, y in zip(a, b))),
        ("z_abs_sum", "zip |a| + |b|", lambda a, b: tuple(abs(x) + abs(y) for x, y in zip(a, b))),
    ]
    for sid, desc, fn in zip_fns:
        specs.append(("fam-zip-pair", sid, [("x0", "(:seq :int)"), ("x1", "(:seq :int)")], "(:seq :int)", desc, lambda a, f=fn: f(a[0], a[1]), "2seq"))

    # 5. Aggregate sum reductions (L -> I)
    agg_sum = [
        ("sum_sq", "sum(x^2)", lambda xs: sum(x * x for x in xs)),
        ("sum_abs", "sum(|x|)", lambda xs: sum(abs(x) for x in xs)),
        ("sum_inc", "sum(x + 1)", lambda xs: sum(x + 1 for x in xs)),
        ("sum_dec", "sum(x - 1)", lambda xs: sum(x - 1 for x in xs)),
        ("sum_dbl", "sum(2*x)", lambda xs: sum(2 * x for x in xs)),
        ("sum_quad", "sum(x^2 + x)", lambda xs: sum(x * x + x for x in xs)),
        ("sum_sq_p1", "sum(x^2 + 1)", lambda xs: sum(x * x + 1 for x in xs)),
        ("sum_pos_part", "sum(max(0, x))", lambda xs: sum(max(0, x) for x in xs)),
        ("sum_idx_wt", "sum(i * xs[i])", lambda xs: sum(i * x for i, x in enumerate(xs))),
        ("sum_idx_add", "sum(i + xs[i])", lambda xs: sum(i + x for i, x in enumerate(xs))),
    ]
    for sid, desc, fn in agg_sum:
        specs.append(("fam-agg-sum", sid, [("x0", "(:seq :int)")], ":int", desc, lambda a, f=fn: f(a[0]), "1seq"))

    # 6. Aggregate extrema reductions (L -> I, non-empty inputs so min_el/max_el agree cleanly)
    agg_ext = [
        ("max_sq", "max_el(x^2)", lambda xs: max((x * x for x in xs), default=0)),
        ("min_sq", "min_el(x^2)", lambda xs: min((x * x for x in xs), default=0)),
        ("max_abs", "max_el(|x|)", lambda xs: max((abs(x) for x in xs), default=0)),
        ("min_abs", "min_el(|x|)", lambda xs: min((abs(x) for x in xs), default=0)),
        ("max_dbl_p1", "max_el(2x + 1)", lambda xs: max((2 * x + 1 for x in xs), default=0)),
        ("min_dbl_m1", "min_el(2x - 1)", lambda xs: min((2 * x - 1 for x in xs), default=0)),
        ("max_neg", "max_el(-x)", lambda xs: max((-x for x in xs), default=0)),
        ("min_neg", "min_el(-x)", lambda xs: min((-x for x in xs), default=0)),
        ("max_inc", "max_el(x + 1)", lambda xs: max((x + 1 for x in xs), default=0)),
        ("min_dec", "min_el(x - 1)", lambda xs: min((x - 1 for x in xs), default=0)),
    ]
    for sid, desc, fn in agg_ext:
        specs.append(("fam-agg-extrema", sid, [("x0", "(:seq :int)")], ":int", desc, lambda a, f=fn: f(a[0]), "1seq_nonempty"))

    # 7. Selective filtering (:aligned / :select, L -> L)
    sel_fns = [
        ("keep_gt1", "keep x > 1", lambda xs: tuple(x for x in xs if x > 1)),
        ("keep_lt_m1", "keep x < -1", lambda xs: tuple(x for x in xs if x < -1)),
        ("keep_nonzero", "keep x != 0", lambda xs: tuple(x for x in xs if x != 0)),
        ("keep_gt_head", "keep x > xs[0]", lambda xs: tuple(x for x in xs if x > xs[0])),
        ("keep_lt_head", "keep x < xs[0]", lambda xs: tuple(x for x in xs if x < xs[0])),
        ("keep_gt_len", "keep x > len(xs)", lambda xs: tuple(x for x in xs if x > len(xs))),
        ("keep_sq_gt4", "keep x^2 > 2", lambda xs: tuple(x for x in xs if x * x > 2)),
        ("keep_idx_gt1", "keep i > 1", lambda xs: tuple(x for i, x in enumerate(xs) if i > 1)),
        ("keep_gt_idx", "keep xs[i] > i", lambda xs: tuple(x for i, x in enumerate(xs) if x > i)),
        ("keep_lt_idx", "keep xs[i] < i", lambda xs: tuple(x for i, x in enumerate(xs) if x < i)),
    ]
    for sid, desc, fn in sel_fns:
        specs.append(("fam-select-keep", sid, [("x0", "(:seq :int)")], "(:seq :int)", desc, lambda a, f=fn: f(a[0]), "1seq_nonempty"))

    # 8. Position index extraction (:where, L -> L)
    whr_fns = [
        ("idx_pos", "where x > 0", lambda xs: tuple(i for i, x in enumerate(xs) if x > 0)),
        ("idx_neg", "where x < 0", lambda xs: tuple(i for i, x in enumerate(xs) if x < 0)),
        ("idx_zero", "where x == 0", lambda xs: tuple(i for i, x in enumerate(xs) if x == 0)),
        ("idx_gt1", "where x > 1", lambda xs: tuple(i for i, x in enumerate(xs) if x > 1)),
        ("idx_even_val", "where x % 2 == 0", lambda xs: tuple(i for i, x in enumerate(xs) if x % 2 == 0)),
        ("idx_odd_val", "where x % 2 == 1", lambda xs: tuple(i for i, x in enumerate(xs) if x % 2 != 0)),
        ("idx_eq_head", "where x == xs[0]", lambda xs: tuple(i for i, x in enumerate(xs) if x == xs[0])),
        ("idx_gt_head", "where x > xs[0]", lambda xs: tuple(i for i, x in enumerate(xs) if x > xs[0])),
        ("idx_gt_i", "where xs[i] > i", lambda xs: tuple(i for i, x in enumerate(xs) if x > i)),
        ("idx_eq_i", "where xs[i] == i", lambda xs: tuple(i for i, x in enumerate(xs) if x == i)),
    ]
    for sid, desc, fn in whr_fns:
        specs.append(("fam-where-idx", sid, [("x0", "(:seq :int)")], "(:seq :int)", desc, lambda a, f=fn: f(a[0]), "1seq_nonempty"))

    # 9. Running scan recurrences (:scan, L -> L)
    def run_scan(xs, step):
        acc = 0
        out = []
        for x in xs:
            acc = step(acc, x)
            out.append(acc)
        return tuple(out)

    scn_fns = [
        ("scan_sq", "running sum of x^2", lambda xs: run_scan(xs, lambda a, x: a + x * x)),
        ("scan_inc", "running sum of x+1", lambda xs: run_scan(xs, lambda a, x: a + x + 1)),
        ("scan_dec", "running sum of x-1", lambda xs: run_scan(xs, lambda a, x: a + x - 1)),
        ("scan_dbl", "running sum of 2x", lambda xs: run_scan(xs, lambda a, x: a + 2 * x)),
        ("scan_sub", "running 0 - sum(x)", lambda xs: run_scan(xs, lambda a, x: a - x)),
        ("scan_abs", "running sum of |x|", lambda xs: run_scan(xs, lambda a, x: a + abs(x))),
        ("scan_horner2", "scan 2*acc + x", lambda xs: run_scan(xs, lambda a, x: 2 * a + x)),
        ("scan_alt", "scan x - acc", lambda xs: run_scan(xs, lambda a, x: x - a)),
        ("scan_pos", "running sum of max(0, x)", lambda xs: run_scan(xs, lambda a, x: a + (x if x > 0 else 0))),
        ("scan_cnt_pos", "running count of x > 0", lambda xs: run_scan(xs, lambda a, x: a + (1 if x > 0 else 0))),
    ]
    for sid, desc, fn in scn_fns:
        specs.append(("fam-scan-acc", sid, [("x0", "(:seq :int)")], "(:seq :int)", desc, lambda a, f=fn: f(a[0]), "1seq_nonempty"))

    # 10. Prefix-chain folds (prefix-fold-endomap, L -> I)
    def run_fold(xs, step):
        acc = 0
        for x in xs:
            acc = step(acc, x)
        return acc

    pf_fns = [
        ("pfold_horner2", "fold 2*acc + x", lambda xs: run_fold(xs, lambda a, x: 2 * a + x)),
        ("pfold_horner2_sub", "fold 2*acc - x", lambda xs: run_fold(xs, lambda a, x: 2 * a - x)),
        ("pfold_sq", "fold acc + x^2", lambda xs: run_fold(xs, lambda a, x: a + x * x)),
        ("pfold_abs", "fold acc + |x|", lambda xs: run_fold(xs, lambda a, x: a + abs(x))),
        ("pfold_alt", "fold x - acc", lambda xs: run_fold(xs, lambda a, x: x - a)),
        ("pfold_inc", "fold acc + x + 1", lambda xs: run_fold(xs, lambda a, x: a + x + 1)),
        ("pfold_dbl", "fold acc + 2*x", lambda xs: run_fold(xs, lambda a, x: a + 2 * x)),
        ("pfold_max0", "fold max(acc, x)", lambda xs: run_fold(xs, lambda a, x: max(a, x))),
        ("pfold_min0", "fold min(acc, x)", lambda xs: run_fold(xs, lambda a, x: min(a, x))),
        ("pfold_pos_sum", "fold acc + (x>0 ? x : 0)", lambda xs: run_fold(xs, lambda a, x: a + (x if x > 0 else 0))),
    ]
    for sid, desc, fn in pf_fns:
        specs.append(("fam-prefix-fold", sid, [("x0", "(:seq :int)")], ":int", desc, lambda a, f=fn: f(a[0]), "prefix"))

    # 11 & 12. Active 10-operator core sub-library compositions (testing operator scope & name pricing
    # across two distinct families: fam-sublib-a and fam-sublib-b, so leave-family-out holds one out
    # while training counts on the other!)
    sub_a = [
        ("sa_rev_inc_dbl", "(reverse (inc_all (dbl_all x0)))", lambda xs: tuple(2 * x + 1 for x in xs)[::-1]),
        ("sa_dbl_rev_tail", "(dbl_all (reverse (tail x0)))", lambda xs: tuple(2 * x for x in xs[1:][::-1])),
        ("sa_inc_fpos_rev", "(inc_all (filter_pos (reverse x0)))", lambda xs: tuple(x + 1 for x in xs[::-1] if x > 0)),
        ("sa_rsum_sq", "(running_sum (sq_all x0))", lambda xs: run_scan(tuple(x * x for x in xs), lambda a, x: a + x)),
        ("sa_neg_rsum_inc", "(neg_all (running_sum (inc_all x0)))", lambda xs: tuple(-y for y in run_scan(tuple(x + 1 for x in xs), lambda a, x: a + x))),
        ("sa_sum_fpos_inc", "(sum (filter_pos (inc_all x0)))", lambda xs: sum(x + 1 for x in xs if x + 1 > 0)),
        ("sa_sum_sq_tail", "(sum (sq_all (tail x0)))", lambda xs: sum(x * x for x in xs[1:])),
        ("sa_dbl_sum_fpos", "(dbl (sum (filter_pos x0)))", lambda xs: 2 * sum(x for x in xs if x > 0)),
        ("sa_inc_sum_sq", "(inc (sum (sq_all x0)))", lambda xs: 1 + sum(x * x for x in xs)),
        ("sa_neg_sum_dbl", "(neg (sum (dbl_all x0)))", lambda xs: -sum(2 * x for x in xs)),
    ]
    for sid, desc, fn in sub_a:
        ret = ":int" if isinstance(fn((1, 2)), int) else "(:seq :int)"
        specs.append(("fam-sublib-a", sid, [("x0", "(:seq :int)")], ret, desc, lambda a, f=fn: f(a[0]), "1seq_nonempty"))

    sub_b = [
        ("sb_inc_rev_dbl", "(inc_all (reverse (dbl_all x0)))", lambda xs: tuple(2 * x + 1 for x in xs[::-1])),
        ("sb_rev_fpos_inc", "(reverse (filter_pos (inc_all x0)))", lambda xs: tuple(x + 1 for x in xs if x + 1 > 0)[::-1]),
        ("sb_sq_tail_rev", "(sq_all (tail (reverse x0)))", lambda xs: tuple(x * x for x in xs[::-1][1:])),
        ("sb_rsum_dbl_tail", "(running_sum (dbl_all (tail x0)))", lambda xs: run_scan(tuple(2 * x for x in xs[1:]), lambda a, x: a + x)),
        ("sb_dbl_fpos_neg", "(dbl_all (filter_pos (neg_all x0)))", lambda xs: tuple(2 * (-x) for x in xs if -x > 0)),
        ("sb_sum_fpos_dbl", "(sum (filter_pos (dbl_all x0)))", lambda xs: sum(2 * x for x in xs if 2 * x > 0)),
        ("sb_sum_inc_tail", "(sum (inc_all (tail x0)))", lambda xs: sum(x + 1 for x in xs[1:])),
        ("sb_inc_sum_fpos", "(inc (sum (filter_pos x0)))", lambda xs: 1 + sum(x for x in xs if x > 0)),
        ("sb_dbl_sum_sq", "(dbl (sum (sq_all x0)))", lambda xs: 2 * sum(x * x for x in xs)),
        ("sb_neg_sum_fpos", "(neg (sum (filter_pos x0)))", lambda xs: -sum(x for x in xs if x > 0)),
    ]
    for sid, desc, fn in sub_b:
        ret = ":int" if isinstance(fn((1, 2)), int) else "(:seq :int)"
        specs.append(("fam-sublib-b", sid, [("x0", "(:seq :int)")], ret, desc, lambda a, f=fn: f(a[0]), "1seq_nonempty"))

    return specs


def draw_for_mode(rng, mode, n_rows):
    if mode == "1seq":
        return make_1seq_inputs(rng, n_rows=n_rows, allow_empty=True)
    if mode == "1seq_nonempty":
        return [((draw_seq(rng, 2, 6, -6, 6)),) for _ in range(n_rows)]
    if mode == "2seq":
        return make_2seq_inputs(rng, n_rows=n_rows)
    if mode == "prefix":
        if n_rows <= 12:
            return make_prefix_1seq_inputs(rng)
        return [((draw_seq(rng, 0, 6, -5, 5)),) for _ in range(n_rows)]
    raise ValueError(mode)


def write_lifted_file(path):
    rng = random.Random(20261211)
    specs = build_lifted_specs()
    with open(path, "w") as out:
        out.write(";;; Multi-route 51-operator lifted library battery for Gate X7 (120 tasks, 12 families).\n")
        out.write(";;; Generated by gates/make-x7-tasks.py from seed 20261211. Kernel sees rows only.\n")
        for fam, sid, params, ret_type, desc, fn, mode in specs:
            for _ in range(50):
                t_in = draw_for_mode(rng, mode, 12 if mode == "prefix" else 10)
                t_rows = [(args, fn(args)) for args in t_in]
                if nondegenerate_rows(t_rows):
                    break
            h_in = draw_for_mode(rng, "1seq" if mode == "prefix" else mode, 100)
            h_rows = [(args, fn(args)) for args in h_in]
            emit_task(out, f"x7-{sid}", fam, params, ret_type, desc, t_rows, h_rows)
    return len(specs)


def write_replay_cohort(path):
    """Write 12 train + 12 held-out tasks testing Step-1 :replay on fresh input draws with renamed
    parameters and cross-task :memo on permuted/shared sub-problems."""
    rng = random.Random(20261212)
    base_specs = [s for i, s in enumerate(build_lifted_specs()) if i % 10 == 0]  # 1 from each of 12 families
    with open(path, "w") as out:
        out.write(";;; Gate X7 replay & memo positive-control cohort (12 train + 12 fresh-draw test tasks).\n")
        for idx, (fam, sid, params, ret_type, desc, fn, mode) in enumerate(base_specs):
            t_in = draw_for_mode(rng, mode, 12 if mode == "prefix" else 10)
            h1_in = draw_for_mode(rng, "1seq" if mode == "prefix" else mode, 100)
            t_rows = [(args, fn(args)) for args in t_in]
            h1_rows = [(args, fn(args)) for args in h1_in]
            emit_task(out, f"x7r-train-{idx:02d}", "x7r-train", params, ret_type, desc, t_rows, h1_rows)

            # Held-out partner: renamed parameters; first 4 tasks permute rows (direct :memo + :replay),
            # remaining 8 tasks draw completely fresh inputs (:replay across new rows + subproblem :memo).
            alt_params = [(f"p{k}", tp) for k, (_, tp) in enumerate(params)]
            if idx < 4:
                t2_rows = list(reversed(t_rows))
            else:
                for _ in range(50):
                    t2_in = draw_for_mode(rng, mode, 12 if mode == "prefix" else 10)
                    t2_rows = [(args, fn(args)) for args in t2_in]
                    if nondegenerate_rows(t2_rows):
                        break
            h2_in = draw_for_mode(rng, "1seq" if mode == "prefix" else mode, 100)
            h2_rows = [(args, fn(args)) for args in h2_in]
            emit_task(out, f"x7r-test-{idx:02d}", "x7r-test", alt_params, ret_type, desc, t2_rows, h2_rows)
    return len(base_specs) * 2


if __name__ == "__main__":
    out_dir = sys.argv[1]
    os.makedirs(out_dir, exist_ok=True)
    n1 = write_lifted_file(os.path.join(out_dir, "x7-lifted.sexp"))
    n2 = write_replay_cohort(os.path.join(out_dir, "x7-replay.sexp"))
    print(f"x7-lifted.sexp: {n1} tasks across 12 families; x7-replay.sexp: {n2} tasks")
