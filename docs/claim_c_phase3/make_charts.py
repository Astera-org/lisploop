#!/usr/bin/env python3
"""Generate Suite C2 coordinate-chart & landmark discovery benchmark (make_charts.py).
Strictly 32 given rows and 200 held-out rows per task (claim_c_reflection_plan.md §4.1 Rule 4;
docs/claim_c_phase3/README.md §6.2 Suite C2):
  - Stage 1 (`charts-stage1.sexp`, 40 raw-array :int landmark tasks across 6 concepts; zero
    transformation tasks, zero pre-seeded coordinates).
  - Stage 2 (`charts-stage2.sexp`, 100 floating-object transformation tasks across 5 held-out
    families: c2-flip, c2-fill, c2-hollow, c2-recolor, c2-slice, 20 tasks each, plus :oracle-rows
    and :oracle-held supplying (xs, l, r) directly for the Oracle Ceiling arm).
"""

import pathlib
import random
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]


def fmt_seq(xs):
    return "(" + " ".join(str(v) for v in xs) + ")"


def sample_padded_canvas(rng, allow_empty=False, min_w=2, max_w=5, markers_only=False, same_marker=False):
    if allow_empty and rng.random() < 0.18:
        n = rng.randint(6, 12)
        return [0] * n, n, -1
    lp = rng.randint(0, 4)
    rp = rng.randint(0, 4)
    if lp == rp and rng.random() < 0.75:
        rp = (rp + 1) % 5
    w = rng.randint(min_w, max_w)
    n = lp + w + rp
    xs = [0] * n
    l_idx = lp
    r_idx = lp + w - 1
    if markers_only:
        c1 = 1 if rng.random() < 0.25 else rng.randint(1, 8)
        c2 = c1 if same_marker else (1 if rng.random() < 0.25 else rng.randint(1, 8))
        xs[l_idx] = c1
        xs[r_idx] = c2
    else:
        for i in range(w):
            c = 1 if (i == 0 and rng.random() < 0.25) else rng.randint(1, 8)
            xs[l_idx + i] = c
    return xs, l_idx, r_idx


def make_stage1_task(rng, idx, family, fn_kind):
    pname = "x0" if idx % 2 == 0 else "xs"
    while True:
        rows_g, rows_h = [], []
        for target_list, nrows in ((rows_g, 32), (rows_h, 200)):
            for r in range(nrows):
                if fn_kind in ("left_partial", "right_partial"):
                    xs, l_idx, r_idx = sample_padded_canvas(rng, allow_empty=(r % 6 == 0))
                    if r == 0:
                        xs = [0, 0, 1, 0, 1, 0]
                        l_idx, r_idx = 2, 4
                    elif r == 1:
                        xs = [0, 0, 0, 0]
                        l_idx, r_idx = 4, -1
                    y = l_idx if fn_kind == "left_partial" else r_idx
                elif fn_kind in ("left_total", "right_total"):
                    xs, l_idx, r_idx = sample_padded_canvas(rng, allow_empty=False)
                    if r == 0:
                        xs = [0, 0, 1, 4, 1, 0]
                        l_idx, r_idx = 2, 4
                    y = l_idx if fn_kind == "left_total" else r_idx
                elif fn_kind == "left_val":
                    xs, l_idx, _ = sample_padded_canvas(rng, allow_empty=False)
                    if r == 0:
                        xs = [0, 0, 1, 5, 0]
                        l_idx = 2
                    y = xs[l_idx]
                elif fn_kind == "nz_count":
                    xs, _, _ = sample_padded_canvas(rng, allow_empty=True)
                    if r == 0:
                        xs = [0, 1, 0, 3, 1, 0]
                    y = sum(1 for v in xs if v > 0)
                else:
                    raise ValueError(fn_kind)
                target_list.append((xs, y))
        ys_g = [y for _, y in rows_g]
        if len(set(ys_g)) >= 4:
            break
    return {
        "name": f"c2-s1-{idx:02d}",
        "family": family,
        "param": pname,
        "returns": ":int",
        "rows": rows_g,
        "held": rows_h,
    }


def apply_stage2(family, variant, xs, l_idx, r_idx):
    n = len(xs)
    w = r_idx - l_idx + 1
    if family == "c2-flip":
        ys = [0] * n
        for i in range(w):
            v = xs[r_idx - i]
            if variant == 0:
                ys[l_idx + i] = v
            elif variant == 1:
                ys[l_idx + i] = -v
            elif variant == 2:
                ys[l_idx + i] = 2 * v
            else:
                ys[l_idx + i] = v * v
        return ys
    if family == "c2-fill":
        ys = [0] * n
        fill_v = xs[l_idx] if variant in (0, 2) else (1 if variant == 1 else xs[r_idx])
        for j in range(l_idx, r_idx + 1):
            ys[j] = fill_v
        return ys
    if family == "c2-hollow":
        ys = [0] * n
        if variant == 0:
            ys[l_idx] = xs[l_idx]
            ys[r_idx] = xs[r_idx]
        elif variant == 1:
            ys[l_idx] = 1
            ys[r_idx] = 1
        elif variant == 2:
            ys[l_idx] = xs[l_idx]
            ys[r_idx] = xs[l_idx]
        else:
            ys[l_idx] = 1
            ys[r_idx] = -1
        return ys
    if family == "c2-recolor":
        ys = [0] * n
        cl, cr = xs[l_idx], xs[r_idx]
        for j in range(n):
            if xs[j] > 0:
                if variant == 0:
                    ys[j] = cl
                elif variant == 1:
                    ys[j] = cr
                elif variant == 2:
                    ys[j] = xs[j] + cl
                else:
                    ys[j] = xs[j] * cl
        return ys
    if family == "c2-slice":
        sub = xs[l_idx : r_idx + 1]
        if variant == 0:
            return list(sub)
        if variant == 1:
            return [v + 1 for v in sub]
        if variant == 2:
            return [2 * v for v in sub]
        return [-v for v in sub]
    raise ValueError(family)


def make_stage2_task(rng, idx, family, variant):
    markers_only = family == "c2-fill"
    same_marker = family == "c2-fill" and variant == 0
    mono_block = family == "c2-hollow" and variant == 2
    while True:
        rows_g, rows_h, orac_g, orac_h = [], [], [], []
        for rlist, olist, nrows in ((rows_g, orac_g, 32), (rows_h, orac_h, 200)):
            for _ in range(nrows):
                xs, l_idx, r_idx = sample_padded_canvas(
                    rng,
                    allow_empty=False,
                    min_w=3,
                    max_w=6,
                    markers_only=markers_only,
                    same_marker=same_marker,
                )
                if mono_block:
                    c = 1 if rng.random() < 0.25 else rng.randint(1, 8)
                    for j in range(l_idx, r_idx + 1):
                        xs[j] = c
                ys = apply_stage2(family, variant, xs, l_idx, r_idx)
                rlist.append((xs, ys))
                olist.append((xs, l_idx, r_idx, ys))
        if len({tuple(y) for _, y in rows_g}) >= 8:
            break
    return {
        "name": f"{family}-{idx:02d}",
        "family": family,
        "variant": variant,
        "rows": rows_g,
        "held": rows_h,
        "orac_rows": orac_g,
        "orac_held": orac_h,
    }


def write_stage1(path, tasks):
    with path.open("w") as out:
        out.write(";;; Suite C2 Stage 1: 40 raw-array scalar landmark tasks (32 given / 200 held-out rows).\n")
        for t in tasks:
            out.write(
                f"(:name {t['name']} :family {t['family']} :params (({t['param']} (:seq :int))) :returns :int\n"
            )
            out.write(
                "  :rows (" + " ".join(f"(({fmt_seq(x)}) {y})" for x, y in t["rows"]) + ")\n"
            )
            out.write(
                "  :held-out (" + " ".join(f"(({fmt_seq(x)}) {y})" for x, y in t["held"]) + "))\n"
            )


def write_stage2(path, tasks):
    with path.open("w") as out:
        out.write(";;; Suite C2 Stage 2: 100 floating-object tasks across 5 held-out families (32/200 rows).\n")
        for t in tasks:
            out.write(
                f"(:name {t['name']} :family {t['family']} :params ((x0 (:seq :int))) :returns (:seq :int)\n"
            )
            out.write(
                "  :rows (" + " ".join(f"(({fmt_seq(x)}) {fmt_seq(y)})" for x, y in t["rows"]) + ")\n"
            )
            out.write(
                "  :held-out (" + " ".join(f"(({fmt_seq(x)}) {fmt_seq(y)})" for x, y in t["held"]) + ")\n"
            )
            out.write(
                "  :oracle-rows ("
                + " ".join(f"(({fmt_seq(x)} {l} {r}) {fmt_seq(y)})" for x, l, r, y in t["orac_rows"])
                + ")\n"
            )
            out.write(
                "  :oracle-held ("
                + " ".join(f"(({fmt_seq(x)} {l} {r}) {fmt_seq(y)})" for x, l, r, y in t["orac_held"])
                + "))\n"
            )


def main():
    out_dir = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else ROOT / "docs/claim_c_phase3/data")
    out_dir.mkdir(parents=True, exist_ok=True)
    rng = random.Random(20261210)

    s1_specs = (
        [("s1-left-partial", "left_partial")] * 10
        + [("s1-left-total", "left_total")] * 8
        + [("s1-right-partial", "right_partial")] * 10
        + [("s1-right-total", "right_total")] * 6
        + [("s1-left-val", "left_val")] * 3
        + [("s1-nz-count", "nz_count")] * 3
    )
    s1_tasks = [make_stage1_task(rng, i, fam, kind) for i, (fam, kind) in enumerate(s1_specs)]

    s2_families = ["c2-flip", "c2-fill", "c2-hollow", "c2-recolor", "c2-slice"]
    s2_tasks = []
    idx = 0
    for fam in s2_families:
        for k in range(20):
            s2_tasks.append(make_stage2_task(rng, idx, fam, k % 4))
            idx += 1

    write_stage1(out_dir / "charts-stage1.sexp", s1_tasks)
    write_stage2(out_dir / "charts-stage2.sexp", s2_tasks)
    print(
        f"Wrote {len(s1_tasks)} Stage-1 tasks and {len(s2_tasks)} Stage-2 tasks (32/200 rows) to {out_dir}"
    )


if __name__ == "__main__":
    main()
