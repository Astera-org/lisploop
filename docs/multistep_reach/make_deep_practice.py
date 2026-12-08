"""make_deep_practice.py DATASETS-DIRECTORY TEST-FILE OUTPUT-FILE: 300 fresh deep tasks (60 at each
depth 2 to 6), made as make_deep.py makes the deep battery but from another random stream, and
with no program that TEST-FILE holds. A practice set for comparing variants of the word chooser."""
import os, random, re, sys
sys.path.insert(0, sys.argv[1])
from gen_common import seqlib, names_in_scope, write_task
test = set(re.findall(r':made-from "([^"]*)"', open(sys.argv[2]).read()))
names = names_in_scope()
with open(sys.argv[3], "w") as out:
    for k in range(2, 7):
        rng = random.Random("deep practice %d" % k)
        seen, written = set(), 0
        while written < 60:
            term = seqlib.random_term(rng, k, names)
            if term is None:
                continue
            env = seqlib.make_inputs(rng, ["xs", "ys"], rows=8)
            text = seqlib.term_str(term)
            if text in seen or text in test or not seqlib.nondegenerate(term, env):
                continue
            seen.add(text)
            write_task(out, "deepp%d-%03d" % (k, written), term, env,
                       seqlib.make_inputs(rng, ["xs", "ys"], rows=100))
            written += 1
