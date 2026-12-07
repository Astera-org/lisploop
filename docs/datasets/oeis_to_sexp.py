"""A random sample of OEIS as v2 tasks in index form: the input is n, the output a(n), with n
counted from 0 at the first listed term. The first GIVEN terms are the rows and the next 8 are
held out. Kept: sequences with at least GIVEN + 8 terms, every one of those terms below 10^6 in
size, and at least 4 distinct values among the given terms.

    python3 -I oeis_to_sexp.py stripped.gz OUT.sexp [COUNT] [GIVEN]
"""
import gzip
import random
import sys

count = int(sys.argv[3]) if len(sys.argv) > 3 else 1000
given = int(sys.argv[4]) if len(sys.argv) > 4 else 12
pool = []
total = 0
for line in gzip.open(sys.argv[1], "rt"):
    if line.startswith("#"):
        continue
    name, _, rest = line.partition(" ")
    terms = [int(t) for t in rest.strip().strip(",").split(",") if t.strip()]
    total += 1
    use = terms[:given + 8]
    if len(use) < given + 8 or max(abs(t) for t in use) >= 10 ** 6 or len(set(use[:given])) < 4:
        continue
    pool.append((name, use))
rng = random.Random(20261206)
sample = sorted(rng.sample(pool, count))
with open(sys.argv[2], "w") as out:
    for name, use in sample:
        rows = ["((%d) %d)" % (n, a) for n, a in enumerate(use)]
        out.write("(:name %s :family oeis\n  :params ((n :int))\n  :returns :int\n  :rows (%s)\n  :held-out (%s))\n" % (
            name.lower(), " ".join(rows[:given]), " ".join(rows[given:])))
print("%d sequences in the file, %d pass the filter, %d sampled" % (total, len(pool), len(sample)))
