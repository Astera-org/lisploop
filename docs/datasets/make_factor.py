"""A ladder of factorization. Two parts are drawn, A over xs and B over ys, each a random typed
composition of K library functions that returns a sequence. Five tasks are made of each pair, on
the same rows:
    a, b     each part alone (their sum is the cost if the search factored perfectly)
    tuple    the pair (A(xs), B(ys)): the split is given by the type
    concat   concat(A(xs), B(ys)): the split is there, and the point of division is not shown
    zipadd   zip_add(A(xs), B(ys)): the parts are mixed element by element
The tuple task has no library function at its root; the other two have one more than a + b.

    python3 make_factor.py OUTPUT-DIRECTORY [PAIRS-PER-K]
"""
import os
import random
import sys
from gen_common import seqlib, L, names_in_scope, lisp, write_rows

directory = sys.argv[1]
pairs = int(sys.argv[2]) if len(sys.argv) > 2 else 40
names = names_in_scope()


def rename(term, old, new):
    if isinstance(term, str):
        return new if term == old else term
    return (term[0],) + tuple(rename(a, old, new) for a in term[1:])


def part(rng, k, leaf):
    while True:
        t = seqlib.random_term(rng, k, names, want=L, p_ys=0.0)
        if t is not None:
            return rename(t, "xs", leaf)


def write(out, name, k, made_from, uses, params, returns, rows, held):
    out.write("(:name %s :operators %d :made-from \"%s\"\n  :uses (%s)\n  :params (%s)\n  :returns %s\n" % (
        name, k, made_from, " ".join(uses), " ".join("(%s (:seq :int))" % p for p in params), returns))
    write_rows(out, ":rows", rows)
    write_rows(out, ":held-out", held)
    out.write(")\n")


files = {form: open(os.path.join(directory, "factor-%s.sexp" % form), "w")
         for form in ("a", "b", "tuple", "concat", "zipadd")}
for k in (2, 3):
    rng = random.Random("factor ladder %d" % k)
    written, seen = 0, set()
    while written < pairs:
        a, b = part(rng, k, "xs"), part(rng, k, "ys")
        env = seqlib.make_inputs(rng, ["xs", "ys"], rows=8)
        held = seqlib.make_inputs(rng, ["xs", "ys"], rows=100)
        key = seqlib.term_str(a) + "/" + seqlib.term_str(b)
        whole = {"concat": ("concat", a, b), "zipadd": ("zip_add", a, b)}
        if key in seen or not all(seqlib.nondegenerate(t, env) for t in (a, b, whole["concat"], whole["zipadd"])):
            continue
        # every form must show both parts: no part empty on every row
        ca, cb = seqlib.eval_term(a, env), seqlib.eval_term(b, env)
        if sum(1 for v in ca if v) < 6 or sum(1 for v in cb if v) < 6:
            continue
        seen.add(key)
        tag = "f%d-%02d" % (k, written)

        def cols(e, t):
            return seqlib.eval_term(t, e)
        for form, term, params in (("a", a, ["xs"]), ("b", b, ["ys"]),
                                   ("concat", whole["concat"], ["xs", "ys"]),
                                   ("zipadd", whole["zipadd"], ["xs", "ys"])):
            def rows(e, term=term, params=params):
                col = cols(e, term)
                return [(tuple(e[p][r] for p in params), col[r]) for r in range(len(col))]
            write(files[form], tag, len(seqlib.term_ops(term)), seqlib.term_str(term),
                  seqlib.term_ops(term), params, "(:seq :int)", rows(env), rows(held))

        def pair_rows(e):
            xa, xb = cols(e, a), cols(e, b)
            return [((e["xs"][r], e["ys"][r]), (xa[r], xb[r])) for r in range(len(xa))]
        write(files["tuple"], tag, 2 * k, "tuple(%s, %s)" % (seqlib.term_str(a), seqlib.term_str(b)),
              seqlib.term_ops(a) + seqlib.term_ops(b), ["xs", "ys"],
              "(:tuple (:seq :int) (:seq :int))", pair_rows(env), pair_rows(held))
        written += 1
    print(k, written)
for f in files.values():
    f.close()
