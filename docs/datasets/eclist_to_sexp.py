"""DreamCoder's list tasks (ellisk42/ec data/list_tasks.json) as a v2 task file: the first GIVEN
of each task's 15 examples as rows, the rest held out. The family is the task's name up to
" with", which is how the file groups its parameterised tasks.

    python3 -I eclist_to_sexp.py list_tasks.json OUT.sexp [GIVEN]
"""
import json
import re
import sys

tasks = json.load(open(sys.argv[1]))
given = int(sys.argv[3]) if len(sys.argv) > 3 else 10
TYPES = {"list-of-int": "(:seq :int)", "int": ":int", "list-of-bool": "(:seq :bool)", "bool": ":bool"}


def lisp(v):
    if isinstance(v, bool):
        return "t" if v else "nil"
    if isinstance(v, list):
        return "(" + " ".join(lisp(x) for x in v) + ")"
    return str(int(v))


with open(sys.argv[2], "w") as out:
    for k, t in enumerate(tasks):
        family = re.sub(r"[^a-z0-9-]+", "-", t["name"].split(" with")[0].lower()).strip("-")
        rows = ["((%s) %s)" % (lisp(e["i"]), lisp(e["o"])) for e in t["examples"]]
        out.write("(:name ec%03d :family %s :made-from \"%s\"\n  :params ((x0 %s))\n  :returns %s\n" % (
            k, family, t["name"], TYPES[t["type"]["input"]], TYPES[t["type"]["output"]]))
        out.write("  :rows (%s)\n  :held-out (%s))\n" % ("\n     ".join(rows[:given]), "\n     ".join(rows[given:])))
print(len(tasks), "tasks,", len({t["name"].split(" with")[0] for t in tasks}), "families")
