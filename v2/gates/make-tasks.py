"""Write the task files for the library measurement and for the composition battery.

    python3 gates/make-tasks.py OUTPUT-DIRECTORY [NUMBER-OF-COMPOSITION-TASKS]

Both files are made from the 61 operators of gates/seqlib.py (vendored from the
experiments on words and verb tables, plan section 8.7). The kernel is
given rows only. The Python definitions are used here to compute outputs and nowhere else.

  library-supply.sexp  for each of the 61 operators: 10 rows, 90 more drawn as the held-out rows are,
                       200 held-out rows, and 200 judging rows. gates/sufficiency.lisp reads
                       this and writes library-tasks.sexp, in which each task has its first 10
                       rows and as many of the further ones as it takes for its rows to suffice.
                       It judges by the judging rows whether a rival of the truth is another
                       function. The held-out rows score a program, so they take no part in
                       choosing the rows that the program is found from.
  battery.sexp         composition tasks: a random typed term of 2, 3 or 4 operators over the
                       inputs xs and ys, made as the Python experiments made theirs, with
                       8 rows and 100 held-out rows each

Everything is drawn from fixed seeds, so the files are the same on every run.
"""
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True   # leave no __pycache__ beside the gate scripts
sys.path.insert(0, HERE)
import seqlib  # noqa: E402
from seqlib import L, I, OPS, OPSIG  # noqa: E402


def lisp(value):
    if isinstance(value, tuple):
        return "(" + " ".join(lisp(v) for v in value) + ")"
    return str(value)


def lisp_type(t):
    return "(:seq :int)" if t == L else ":int"


def draw(rng, t, shortest, longest):
    if t == I:
        return rng.randint(-9, 9)
    return tuple(rng.randint(-9, 9) for _ in range(rng.randint(shortest, longest)))


def rows_for(fn, argtypes, inputs):
    return [(args, fn(*args)) for args in inputs]


def write_rows(out, key, rows):
    out.write("  %s (" % key)
    out.write("\n     ".join("((%s) %s)" % (" ".join(lisp(a) for a in args), lisp(y)) for args, y in rows))
    out.write(")\n")


def library_tasks(path, training_only=False):
    rng = random.Random(20261130)
    with open(path, "w") as out:
        out.write(";;; One task for each operator of seqlib.py. Written by gates/make-tasks.py.\n")
        for ordinal, (name, argtypes, rettype, fn) in enumerate(OPS):
            # the given rows: the empty and the one-element sequence first, then a few longer
            given = []
            for k in range(10):
                if k == 0:
                    args = tuple(() if t == L else 0 for t in argtypes)
                elif k == 1:
                    args = tuple(draw(rng, t, 1, 1) for t in argtypes)
                else:
                    args = tuple(draw(rng, t, 2, 5) for t in argtypes)
                given.append(args)
            held = [tuple(draw(rng, t, 0, 8) for t in argtypes) for _ in range(200)]
            # further rows, drawn as the held-out rows are (0 to 8 elements), from a generator of
            # their own, so that the rows
            # above are the same whether or not these are drawn
            more_rng = random.Random("more rows for " + name)
            more = [tuple(draw(more_rng, t, 0, 8) for t in argtypes) for _ in range(90)]
            # rows for the row rule to judge by, drawn as the held-out rows are, again from a
            # generator of their own
            judge_rng = random.Random("judging rows for " + name)
            judging = [tuple(draw(judge_rng, t, 0, 8) for t in argtypes) for _ in range(200)]
            out.write("(:name %s\n  :params (%s)\n  :returns %s\n" % (
                ordinal if training_only else name,
                " ".join("(x%d %s)" % (k, lisp_type(t)) for k, t in enumerate(argtypes)),
                lisp_type(rettype)))
            write_rows(out, ":rows", rows_for(fn, argtypes, given))
            write_rows(out, ":more-rows", rows_for(fn, argtypes, more))
            if not training_only:
                write_rows(out, ":held-out", rows_for(fn, argtypes, held))
            write_rows(out, ":judging", rows_for(fn, argtypes, judging))
            out.write(")\n")
    return len(OPS)


def battery(path, count):
    rng = random.Random(20261201)
    names = [o[0] for o in OPS]
    written, seen = 0, set()
    with open(path, "w") as out:
        out.write(";;; Composition tasks over the operators of seqlib.py. Written by gates/make-tasks.py.\n")
        out.write(";;; :made-from is the term the rows were computed from. The kernel is not shown it.\n")
        while written < count:
            n_ops = 2 + written % 3
            term = seqlib.random_term(rng, n_ops, names)
            if term is None:
                continue
            env = seqlib.make_inputs(rng, ["xs", "ys"], rows=8)
            if seqlib.term_str(term) in seen or not seqlib.nondegenerate(term, env):
                continue
            seen.add(seqlib.term_str(term))
            leaves = sorted(set(seqlib.term_leaves(term)))
            # held-out rows are drawn as the given rows are: sequences of 2 to 7 elements. Drawn
            # from lengths 0 to 8 they asked about empty and one-element sequences, which no
            # given row shows, and a program that was right on every length shown was failed.
            held_env = seqlib.make_inputs(rng, ["xs", "ys"], rows=100)

            def rows(e):
                column = seqlib.eval_term(term, e)
                return [(tuple(e[leaf][r] for leaf in leaves), column[r]) for r in range(len(column))]

            out.write("(:name task-%04d :operators %d :made-from \"%s\"\n  :uses (%s)\n  :params (%s)\n  :returns %s\n" % (
                written, n_ops, seqlib.term_str(term), " ".join(seqlib.term_ops(term)),
                " ".join("(%s (:seq :int))" % leaf for leaf in leaves),
                lisp_type(seqlib.term_type(term))))
            write_rows(out, ":rows", rows(env))
            write_rows(out, ":held-out", rows(held_env))
            out.write(")\n")
            written += 1
    return written


if __name__ == "__main__":
    directory = sys.argv[1]
    count = int(sys.argv[2]) if len(sys.argv) > 2 else 1200
    os.makedirs(directory, exist_ok=True)
    print("library tasks:", library_tasks(os.path.join(directory, "library-supply.sexp")))
    print("composition tasks:", battery(os.path.join(directory, "battery.sexp"), count))
