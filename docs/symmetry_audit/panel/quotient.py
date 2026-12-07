"""What a symmetry would save on the panel: each task posed again with its symmetry divided out.

    python3 docs/symmetry_audit/panel/quotient.py write      (writes the quotient tasks)
    sbcl --noinform --dynamic-space-size 8000 --script docs/symmetry_audit/panel/quotient.lisp
    python3 docs/symmetry_audit/panel/quotient.py compare    (the two searches side by side)

With the word `added` after each of the three commands, the folded coordinates do not replace
the inputs they are made from. They are given beside all the inputs of the task, which is what
a mechanism in the kernel would do: it could offer lo and hi as two more leaves, and could not
take x0 and x1 away. The files are then quotient-added.sexp and quotient-added.txt.

Nothing in the kernel finds a symmetry. This measures what finding one could be worth. A task
of the held-out half of the panel is rewritten so that its inputs are the coordinates in which
the symmetry is already used, and the default search is run on the rewritten task with the same
budget. The rows and the held-out rows are the same rows, with the inputs replaced.

  fold       x0 and x1 are replaced by lo and hi, the smaller and the larger of the two; or x0
             is replaced by a, its absolute value. The answer is then a term of at most one
             operator, where the task as posed needs a conditional.
  fold-seq   the sequences lo and hi are given, element by element the smaller and the larger
             of xs[i] and ys[i], or of xs[i] and xs[i+1].
  reflect,   the output is xs followed by a map m of xs or of its reverse. With the reflection
  period     or the period known, what is left to find is m on the elements. The quotient task
             is "m of xs", one task for each of the three maps.

The cost of finding the symmetry is not in the quotient's cells, so the ratio is a ceiling on
what a mechanism that finds it could save, and not a measurement of such a mechanism.

Files: v2/gates/results/tasks/symmetry.sexp is read; v2/gates/results/laws/quotient.sexp is
written; quotient.lisp writes v2/gates/results/laws/quotient.txt; compare reads that file and
v2/gates/results/symmetry-off.txt.
"""
import os
import re
import sys
from collections import OrderedDict

HERE = os.path.dirname(os.path.abspath(__file__))
RESULTS = os.path.join(HERE, "..", "..", "..", "v2", "gates", "results")
PANEL = os.path.join(RESULTS, "tasks", "symmetry.sexp")
TASKS = os.path.join(RESULTS, "laws", "quotient.sexp")
OUTPUT = os.path.join(RESULTS, "laws", "quotient.txt")
TASKS_ADDED = os.path.join(RESULTS, "laws", "quotient-added.sexp")
OUTPUT_ADDED = os.path.join(RESULTS, "laws", "quotient-added.txt")
SEQ = "(:seq :int)"
MAPS = OrderedDict([("-v", lambda v: -v), ("v - 1", lambda v: v - 1), ("v * v", lambda v: v * v)])


def read(text):
    """The forms of TEXT: lists, strings as str, integers as int, other atoms as ("atom", s)."""
    tokens = [t for t in re.findall(r'"(?:[^"\\]|\\.)*"|;[^\n]*|[()]|[^\s()";]+', text)
              if not t.startswith(";")]
    position = 0

    def form():
        nonlocal position
        token = tokens[position]
        position += 1
        if token == "(":
            items = []
            while tokens[position] != ")":
                items.append(form())
            position += 1
            return items
        if token.startswith('"'):
            return token[1:-1]
        return int(token) if re.fullmatch(r"-?\d+", token) else ("atom", token)

    forms = []
    while position < len(tokens):
        forms.append(form())
    return forms


def fields(form):
    return {form[i][1].lstrip(":"): form[i + 1] for i in range(0, len(form), 2)}


def written(value):
    if isinstance(value, (list, tuple)):
        return "(" + " ".join(written(v) for v in value) + ")"
    return str(value)


def quotient(task, added):
    """(params, change): the parameters of the quotient task, and the function from the inputs
    of a row of TASK to the inputs of the same row of the quotient. None if TASK has none.
    The folded coordinates replace the inputs they are made from, or with ADDED they are given
    beside all the inputs of TASK."""
    family, made = task["family"][1], task["made-from"]
    params = [(p[0][1], written_type(p[1])) for p in task["params"]]
    if family == "fold" and "min, max of x0, x1" in made:
        fresh, used = [("lo", ":int"), ("hi", ":int")], 2
        values = lambda a: [min(a[0], a[1]), max(a[0], a[1])]
    elif family == "fold" and "a = |x0|" in made:
        fresh, used = [("a", ":int")], 1
        values = lambda a: [abs(a[0])]
    elif family == "fold-seq" and "xs[i], ys[i]" in made:
        fresh, used = [("lo", SEQ), ("hi", SEQ)], 2
        values = lambda a: [[min(p, q) for p, q in zip(a[0], a[1])],
                            [max(p, q) for p, q in zip(a[0], a[1])]]
    elif family == "fold-seq" and "xs[i], xs[i+1]" in made:
        fresh, used = [("lo", SEQ), ("hi", SEQ)], 1
        values = lambda a: [[min(p, q) for p, q in zip(a[0], a[0][1:])],
                            [max(p, q) for p, q in zip(a[0], a[0][1:])]]
    else:
        return None
    if added:
        return params + fresh, lambda a: list(a) + values(a)
    return fresh + params[used:], lambda a: values(a) + list(a[used:])


def write(added):
    tasks = [fields(form) for form in read(open(PANEL).read())]
    out, maps_done = [], set()
    for task in tasks:
        if task["held"] == ("atom", "nil"):
            continue
        name, family, made = task["name"][1], task["family"][1], task["made-from"]
        found = quotient(task, added)
        if found:
            params, change = found
            rows = [(change(a), y) for a, y in task["rows"]]
            held = [(change(a), y) for a, y in task["held-out"]]
            out.append((name, family, made, params, written_type(task["returns"]), rows, held))
        elif family in ("reflect", "period") and not added:
            m = made.split("m(v) = ")[1]
            if m not in maps_done:
                maps_done.add(m)
                rows = [([a[0]], [MAPS[m](v) for v in a[0]]) for a, _ in task["rows"]]
                held = [([a[0]], [MAPS[m](v) for v in a[0]]) for a, _ in task["held-out"]]
                out.append(("map-%d" % len(maps_done), "map", "m of xs, where m(v) = %s" % m,
                            [("xs", SEQ)], SEQ, rows, held))
    path = TASKS_ADDED if added else TASKS
    with open(path, "w") as f:
        f.write(";;; The quotient tasks. Written by docs/symmetry_audit/panel/quotient.py.\n")
        for name, family, made, params, returns, rows, held in out:
            f.write('(:name %s :family %s :made-from "%s"\n' % (name, family, made))
            f.write("  :params (%s)\n" % " ".join("(%s %s)" % p for p in params))
            f.write("  :returns %s\n" % returns)
            f.write("  :rows (%s)\n" % "\n     ".join(written(r) for r in rows))
            f.write("  :held-out (%s))\n" % "\n     ".join(written(r) for r in held))
    print("%d quotient tasks written to %s" % (len(out), os.path.normpath(path)))


def written_type(form):
    if isinstance(form, list):
        return "(" + " ".join(written_type(f) for f in form) + ")"
    return form[1]


def lines(path):
    tasks = OrderedDict()
    for line in open(path):
        head, made, program = [part.strip() for part in line.rstrip("\n").split(" | ", 2)]
        name, family, _, verdict, work = head.split()[:5]
        tasks[name] = dict(family=family, verdict=verdict, work=int(work), made=made,
                           program=program)
    return tasks


OTHERS = OrderedDict([
    ("divided", (OUTPUT, "its symmetry divided out")),
    ("added", (OUTPUT_ADDED, "the folded coordinates given beside its inputs")),
    ("minmax", (os.path.join(RESULTS, "laws", "scope-minmax.txt"),
                "the library's min, max and abs in scope (scope.lisp)")),
    ("all", (os.path.join(RESULTS, "laws", "scope-all.txt"),
             "all 51 functions of the library in scope (scope.lisp)")),
    ("folds", (os.path.join(RESULTS, "laws", "scope-folds.txt"),
               "min, max, abs and the sequence folds the kernel finds in scope (scope.lisp)")),
    ("all+folds", (os.path.join(RESULTS, "laws", "scope-all+folds.txt"),
                   "all 51 functions and the sequence folds in scope (scope.lisp)"))])


def compare(which):
    posed = lines(os.path.join(RESULTS, "symmetry-off.txt"))
    path, what = OTHERS[which]
    divided = lines(path)
    print("Each task as the panel poses it, and with %s (default search)" % what)
    print("%-9s %-9s %-12s %12s   %-12s %10s %9s   %s" % (
        "task", "family", "as posed", "cells", which, "cells", "ratio", "program found"))
    by = OrderedDict()
    for name, q in divided.items():
        if name not in posed:
            continue
        p = posed[name]
        ratio = p["work"] / q["work"]
        mark = ">" if p["verdict"] != "sound" and q["verdict"] == "sound" else " "
        print("%-9s %-9s %-12s %12s   %-12s %10s %s%8.0f   %s" % (
            name, q["family"], p["verdict"], format(p["work"], ","), q["verdict"],
            format(q["work"], ","), mark, ratio, q["program"]))
        entry = by.setdefault(q["family"], dict(n=0, sound_p=0, sound_q=0, work_p=0, work_q=0))
        entry["n"] += 1
        entry["sound_p"] += p["verdict"] == "sound"
        entry["sound_q"] += q["verdict"] == "sound"
        entry["work_p"] += p["work"]
        entry["work_q"] += q["work"]
    print()
    for family, e in by.items():
        print("%-9s %2d tasks: sound %2d as posed and %2d %s; cells %s and %s, a ratio "
              "of %.0f" % (family, e["n"], e["sound_p"], e["sound_q"], which,
                           format(e["work_p"], ","), format(e["work_q"], ","),
                           e["work_p"] / e["work_q"]))
    alone = [(name, q) for name, q in divided.items() if name not in posed]
    if alone:
        print("\nThe maps that are left of the reflect and period tasks, posed alone")
    for name, q in alone:
        print("%-9s %-12s %12s   %s   %s" % (name, q["verdict"], format(q["work"], ","),
                                             q["made"], q["program"]))


if __name__ == "__main__":
    if sys.argv[1] == "write":
        write("added" in sys.argv[2:])
    else:
        compare(sys.argv[2] if len(sys.argv) > 2 else "divided")
