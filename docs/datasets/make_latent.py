"""A battery with a hidden library. 24 macros, each a random typed composition of 2 of the 51
functions in scope, are drawn once. A task is a chain of 1 to 4 macros, the macros drawn with
Zipf weights, written out as a term of 2 to 8 library functions. The solver is shown rows only,
as in the battery of X4; the macros are written to a library file that only the oracle arm reads.

    python3 make_latent.py OUTPUT-DIRECTORY [SEED-WORD]
writes latent-train.sexp, latent-held.sexp and latent-macros.sexp.
"""
import os
import random
import sys
from gen_common import seqlib, L, I, names_in_scope, write_task, lisp_type

directory = sys.argv[1]
word = sys.argv[2] if len(sys.argv) > 2 else "latent"
names = names_in_scope()
rng = random.Random("hidden library " + word)
MACROS = 24

# --- the hidden library
macros = []          # (name, term over xs/ys, leaves, return type)
seen = set()
while len(macros) < MACROS:
    term = seqlib.random_term(rng, 2, names, want=L if len(macros) < 18 else None)
    if term is None:
        continue
    env = seqlib.make_inputs(rng, ["xs", "ys"], rows=24)
    if seqlib.term_str(term) in seen or not seqlib.nondegenerate(term, env):
        continue
    seen.add(seqlib.term_str(term))
    macros.append(("m%02d" % len(macros), term, sorted(set(seqlib.term_leaves(term))),
                   seqlib.term_type(term)))
rng.shuffle(macros)   # so that the frequent macros are not all sequence-valued by construction
macros = [("m%02d" % k, t, lv, ty) for k, (_, t, lv, ty) in enumerate(macros)]
weights = [1.0 / (k + 1) for k in range(MACROS)]


def subst(term, binding):
    if isinstance(term, str):
        return binding[term]
    return (term[0],) + tuple(subst(a, binding) for a in term[1:])


def chain(n):
    """A chain of N macros as (expanded term, list of macro names), or None."""
    used = []

    def build(k, want_list):
        for _ in range(50):
            name, term, leaves, ty = rng.choices(macros, weights)[0]
            if want_list and ty != L:
                continue
            binding = {}
            inner_at = rng.choice(leaves) if k > 1 else None
            for leaf in leaves:
                if leaf == inner_at:
                    sub = build(k - 1, True)
                    if sub is None:
                        return None
                    binding[leaf] = sub
                else:
                    binding[leaf] = rng.choice(["xs", "xs", "ys"])
            used.append(name)
            return subst(term, binding)
        return None

    term = build(n, False)
    return (term, list(reversed(used))) if term is not None else None


def kernel_term(term, binding):
    if isinstance(term, str):
        return binding[term]
    return "(" + " ".join([term[0]] + [kernel_term(a, binding) for a in term[1:]]) + ")"


with open(os.path.join(directory, "latent-macros.sexp"), "w") as out:
    out.write(";;; The hidden library of the latent battery. Only the oracle arm reads it.\n")
    for name, term, leaves, ty in macros:
        binding = {leaf: "a%d" % k for k, leaf in enumerate(leaves)}
        out.write("(:name %s :params (%s) :returns %s :program %s :origin :hidden :note \"%s\")\n" % (
            name, " ".join("(%s (:seq :int))" % binding[leaf] for leaf in leaves), lisp_type(ty),
            kernel_term(term, binding), seqlib.term_str(term)))

plan = [(1, 24), (2, 120), (3, 120), (4, 60)]
seen, total = set(), 0
files = {False: open(os.path.join(directory, "latent-train.sexp"), "w"),
         True: open(os.path.join(directory, "latent-held.sexp"), "w")}
for n, count in plan:
    written, tries = 0, 0
    while written < count and tries < 200000:
        tries += 1
        made = chain(n)
        if made is None:
            continue
        term, used = made
        env = seqlib.make_inputs(rng, ["xs", "ys"], rows=8)
        if seqlib.term_str(term) in seen or not seqlib.nondegenerate(term, env):
            continue
        seen.add(seqlib.term_str(term))
        write_task(files[written % 2 == 1], "lat%d-%03d" % (n, written), term, env,
                   seqlib.make_inputs(rng, ["xs", "ys"], rows=100),
                   extra=" :nmacros %d :macros (%s)" % (n, " ".join(used)))
        written += 1
    total += written
    print("chains of", n, "macros:", written)
for f in files.values():
    f.close()
print("macros:", ", ".join("%s=%s" % (m[0], seqlib.term_str(m[1])) for m in macros))
