#!/usr/bin/env python3
"""Generate Suite C2 `spectral.sexp` (40 spectral/difference dual-chart tasks + 40 non-spectral controls),
plus data-only `.sexp` library fixtures `spectral-ops.sexp` and `concat-op.sexp`.
32 given rows and 200 held-out rows per task (Section 4.1 Rule 4).
Zero domain terms in Lisp harnesses (Section 4.1 Rule 1).
"""
import pathlib
import random
import sys

ROOT = pathlib.Path("/home/tlh24/lisploop")
sys.path.insert(0, str(ROOT / "v2/gates"))
import seqlib  # noqa: E402


def library_names():
    names = []
    for line in (ROOT / "v2/gates/library.sexp").read_text().splitlines():
        if line.startswith("(:name "):
            names.append(line.split()[1])
    return names


def fmt_list(xs):
    return "(" + " ".join(str(v) for v in xs) + ")"


def dyadic_conv(a, b):
    return tuple(sum(a[j] * b[i ^ j] for j in range(4)) for i in range(4))


def cum_sum(seq):
    acc, out = 0, []
    for x in seq:
        acc += x
        out.append(acc)
    return tuple(out)


WHT_SPECS = [
    ("conv(xs, ys)", 2, lambda a, b: dyadic_conv(a, b)),
    ("conv(xs, xs)", 1, lambda a: dyadic_conv(a, a)),
    ("conv(xs, ys) - conv(ys, ys)", 2, lambda a, b: tuple(u - v for u, v in zip(dyadic_conv(a, b), dyadic_conv(b, b)))),
    ("conv(xs, ys) + conv(xs, xs)", 2, lambda a, b: tuple(u + v for u, v in zip(dyadic_conv(a, b), dyadic_conv(a, a)))),
    ("2 * conv(xs, ys)", 2, lambda a, b: tuple(2 * u for u in dyadic_conv(a, b))),
    ("conv(xs, xs) - xs_sum_dc", 1, lambda a: dyadic_conv(a, tuple(-x for x in a))),
    ("conv(xs, ys) + conv(ys, ys)", 2, lambda a, b: tuple(u + v for u, v in zip(dyadic_conv(a, b), dyadic_conv(b, b)))),
    ("conv(xs + ys, xs - ys)", 2, lambda a, b: tuple(u - v for u, v in zip(dyadic_conv(a, a), dyadic_conv(b, b)))),
    ("3 * conv(xs, xs)", 1, lambda a: tuple(3 * u for u in dyadic_conv(a, a))),
    ("conv(xs, ys) - conv(xs, xs)", 2, lambda a, b: tuple(u - v for u, v in zip(dyadic_conv(a, b), dyadic_conv(a, a)))),
]

DIFF_SPECS = [
    ("cumsum(x^2 + x)", 1, lambda a: cum_sum([x * x + x for x in a])),
    ("cumsum(x^2 + 2x)", 1, lambda a: cum_sum([x * x + 2 * x for x in a])),
    ("cumsum(x^2 - x)", 1, lambda a: cum_sum([x * x - x for x in a])),
    ("cumsum(x^2 - 2x)", 1, lambda a: cum_sum([x * x - 2 * x for x in a])),
    ("cumsum(2x^2 + x)", 1, lambda a: cum_sum([2 * x * x + x for x in a])),
    ("cumsum(2x^2 - x)", 1, lambda a: cum_sum([2 * x * x - x for x in a])),
    ("cumsum(x^3 - x)", 1, lambda a: cum_sum([x * x * x - x for x in a])),
    ("cumsum(x^3 + x)", 1, lambda a: cum_sum([x * x * x + x for x in a])),
    ("cumsum(x^2 + 3x)", 1, lambda a: cum_sum([x * x + 3 * x for x in a])),
    ("cumsum(3x^2 - x)", 1, lambda a: cum_sum([3 * x * x - x for x in a])),
]


def write_library_fixtures(out_dir):
    (out_dir / "concat-op.sexp").write_text(
        ";;; Library entry for concat (from v2/gates/unfound.lisp:76)\n"
        "(:name concat :params ((x0 (:seq :int)) (x1 (:seq :int))) :returns (:seq :int) "
        ":program (tabulate (+ (length x0) (length x1)) (lambda (v0) (try (at x0 v0) (at x1 (- v0 (length x0)))))) "
        ":origin :fixture :work 0 :evidence 100.0 :note \"factor-concat fixture\")\n"
    )
    (out_dir / "spectral-ops.sexp").write_text(
        ";;; Library entries for 4-point Walsh-Hadamard & finite-difference chart operators\n"
        "(:name wht4 :params ((x0 (:seq :int))) :returns (:seq :int) "
        ":program (tabulate (+ (+ 1 1) (+ 1 1)) (lambda (v0) "
        "(if (< v0 (+ 1 1)) "
        "(if (< v0 1) (+ (+ (at x0 0) (at x0 1)) (+ (at x0 (+ 1 1)) (at x0 (+ 1 (+ 1 1))))) "
        "(+ (- (at x0 0) (at x0 1)) (- (at x0 (+ 1 1)) (at x0 (+ 1 (+ 1 1)))))) "
        "(if (< v0 (+ 1 (+ 1 1))) (- (+ (at x0 0) (at x0 1)) (+ (at x0 (+ 1 1)) (at x0 (+ 1 (+ 1 1))))) "
        "(- (- (at x0 0) (at x0 1)) (- (at x0 (+ 1 1)) (at x0 (+ 1 (+ 1 1))))))))) "
        ":origin :fixture :work 0 :evidence 100.0 :note \"spectral fixture\")\n"
        "(:name div4_all :params ((x0 (:seq :int))) :returns (:seq :int) "
        ":program (tabulate (length x0) (lambda (v0) (/ (at x0 v0) (+ (+ 1 1) (+ 1 1))))) "
        ":origin :fixture :work 0 :evidence 100.0 :note \"spectral fixture\")\n"
        "(:name diff_chart :params ((x0 (:seq :int))) :returns (:seq :int) "
        ":program (tabulate (length x0) (lambda (v0) (if (= v0 0) (at x0 0) (- (at x0 v0) (at x0 (- v0 1)))))) "
        ":origin :fixture :work 0 :evidence 100.0 :note \"spectral fixture\")\n"
    )


def rand_vec4(rng):
    return tuple(rng.randint(-4, 4) for _ in range(4))


def main():
    out_dir = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else ROOT / "docs/claim_c_phase2/data")
    out_dir.mkdir(parents=True, exist_ok=True)
    write_library_fixtures(out_dir)
    rng = random.Random(20261209)
    names = library_names()

    with open(out_dir / "spectral.sexp", "w") as out:
        out.write(";;; Suite C2 spectral & finite-difference dual-chart benchmark (40 spectral + 40 controls, 32/200 rows).\n")
        # 20 WHT spectral tasks + 20 finite-difference PDE tasks
        for idx in range(40):
            fam = "wht" if idx < 20 else "diff"
            desc, arity, fn = (WHT_SPECS[idx % len(WHT_SPECS)] if fam == "wht"
                               else DIFF_SPECS[(idx - 20) % len(DIFF_SPECS)])
            given, held = [], []
            for dst, cnt in ((given, 32), (held, 200)):
                for _ in range(cnt):
                    ins = tuple(rand_vec4(rng) for _ in range(arity))
                    dst.append((ins, fn(*ins)))
            params = "((xs (:seq :int)))" if arity == 1 else "((xs (:seq :int)) (ys (:seq :int)))"
            oracle = "wht4" if fam == "wht" else "diff_chart"
            out.write(f'(:name sp-{fam}-{idx:02d} :family spectral-{fam} :oracle-chart {oracle} :made-from "{desc}"\n')
            out.write(f"  :params {params} :returns (:seq :int)\n")
            out.write("  :rows (" + "\n         ".join(
                "(" + "(" + " ".join(fmt_list(x) for x in ins) + f") {fmt_list(y)})" for ins, y in given) + ")\n")
            out.write("  :held-out (" + "\n             ".join(
                "(" + "(" + " ".join(fmt_list(x) for x in ins) + f") {fmt_list(y)})" for ins, y in held) + "))\n")

        # 40 non-spectral control tasks drawn from standard library compositions
        written, seen = 0, set()
        while written < 40:
            k = 2 + (written % 2)
            t = seqlib.random_term(rng, k, names, want=seqlib.L, p_ys=0.5)
            if t is None:
                continue
            s = seqlib.term_str(t)
            if s in seen:
                continue
            env_g = seqlib.make_inputs(rng, ["xs", "ys"], rows=32)
            env_h = seqlib.make_inputs(rng, ["xs", "ys"], rows=200)
            if not seqlib.nondegenerate(t, env_g):
                continue
            seen.add(s)
            yg = seqlib.eval_term(t, env_g)
            yh = seqlib.eval_term(t, env_h)
            out.write(f'(:name sp-ctrl-{written:02d} :family control :made-from "{s}"\n')
            out.write("  :params ((xs (:seq :int)) (ys (:seq :int))) :returns (:seq :int)\n")
            out.write("  :rows (" + "\n         ".join(
                f"(({fmt_list(env_g['xs'][r])} {fmt_list(env_g['ys'][r])}) {fmt_list(yg[r])})" for r in range(32)) + ")\n")
            out.write("  :held-out (" + "\n             ".join(
                f"(({fmt_list(env_h['xs'][r])} {fmt_list(env_h['ys'][r])}) {fmt_list(yh[r])})" for r in range(200)) + "))\n")
            written += 1

    print(f"Wrote 80 tasks (40 spectral/diff + 40 controls) and library fixtures to {out_dir}")


if __name__ == "__main__":
    main()
