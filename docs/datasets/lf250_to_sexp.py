"""The List Function 250 (Rule et al.) as a v2 task file: ordering 1 of each concept, the first
GIVEN examples as rows and the rest held out. Also writes the 250 truth programs, one to a line.

    python3 -I lf250_to_sexp.py JSON-DIRECTORY OUT.sexp OUT-programs.txt [GIVEN]
"""
import json
import os
import sys

src, out_path, prog_path = sys.argv[1], sys.argv[2], sys.argv[3]
given = int(sys.argv[4]) if len(sys.argv) > 4 else 8


def seq(xs):
    return "(" + " ".join(str(int(x)) for x in xs) + ")"


with open(out_path, "w") as out, open(prog_path, "w") as progs:
    for k in range(1, 251):
        d = json.load(open(os.path.join(src, "c%03d_1.json" % k)))
        rows = ["((%s) %s)" % (seq(e["i"]), seq(e["o"])) for e in d["data"]]
        program = " ".join(str(d["program"]).split())
        progs.write("c%03d\t%s\n" % (k, program))
        out.write("(:name c%03d :family %d\n  :params ((x0 (:seq :int)))\n  :returns (:seq :int)\n" % (
            k, 1 if k <= 80 else 2 if k <= 100 else 3))
        out.write("  :rows (%s)\n  :held-out (%s))\n" % ("\n     ".join(rows[:given]), "\n     ".join(rows[given:])))
print("written")
