"""Random typed compositions of exactly K library functions, K = 2..8, made as the battery's
are (gates/make-tasks.py), over the 51 functions in scope only, so every task has an answer.

    python3 make_deep.py OUTPUT-DIRECTORY [TASKS-PER-DEPTH]
"""
import os
import random
import sys
from gen_common import seqlib, names_in_scope, write_task

directory = sys.argv[1]
count = int(sys.argv[2]) if len(sys.argv) > 2 else 60
names = names_in_scope()
for k in range(2, 9):
    rng = random.Random("deep battery %d" % k)
    seen, written = set(), 0
    with open(os.path.join(directory, "deep-%d.sexp" % k), "w") as out:
        while written < count:
            term = seqlib.random_term(rng, k, names)
            if term is None:
                continue
            env = seqlib.make_inputs(rng, ["xs", "ys"], rows=8)
            if seqlib.term_str(term) in seen or not seqlib.nondegenerate(term, env):
                continue
            seen.add(seqlib.term_str(term))
            write_task(out, "deep%d-%03d" % (k, written), term, env,
                       seqlib.make_inputs(rng, ["xs", "ys"], rows=100))
            written += 1
    print(k, written)
