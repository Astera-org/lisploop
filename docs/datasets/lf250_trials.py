"""The List Function 250 in the trial form of Rule et al.: for K = 1..10, a task file in which
each concept is given its first K examples (ordering 1) and held out on example K+1.

    python3 -I lf250_trials.py JSON-DIRECTORY OUTPUT-DIRECTORY
"""
import json
import os
import sys

src, dst = sys.argv[1], sys.argv[2]


def seq(xs):
    return "(" + " ".join(str(int(x)) for x in xs) + ")"


for given in range(1, 11):
    with open(os.path.join(dst, "lf250-given%02d.sexp" % given), "w") as out:
        for k in range(1, 251):
            d = json.load(open(os.path.join(src, "c%03d_1.json" % k)))
            rows = ["((%s) %s)" % (seq(e["i"]), seq(e["o"])) for e in d["data"]]
            out.write("(:name c%03d :family %d\n  :params ((x0 (:seq :int)))\n  :returns (:seq :int)\n" % (
                k, 1 if k <= 80 else 2 if k <= 100 else 3))
            out.write("  :rows (%s)\n  :held-out (%s))\n" % ("\n     ".join(rows[:given]), rows[given]))
print("written")
