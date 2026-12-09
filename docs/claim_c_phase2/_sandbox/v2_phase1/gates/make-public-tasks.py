"""Write the task files of the four task sets from outside, which gates/public.lisp runs.

    python3 -I gates/make-public-tasks.py DATA-DIRECTORY OUTPUT-DIRECTORY

DATA-DIRECTORY is what gates/public/fetch.sh downloads. Nothing in it is run or imported: the
files are read as JSON or as text. A task is a function to be found from rows; the kernel is
shown rows and nothing else, so no set brings an operator, a constant or a hint with it.

  lf250.sexp   The List Function 250 (Rule et al., Nature Communications 2024): 250 functions
               from a list of naturals to a list. Ordering 1 of each; of its 11 examples the
               first 8 are rows and the last 3 are held out.
  eclist.sexp  DreamCoder's list tasks (Ellis et al., PLDI 2021): 217 tasks in 56 families. Of
               a task's 15 examples the first 10 are rows and the last 5 are held out. The
               family is the task's name up to " with".
  sygus.sexp   The SyGuS strings by example, the FlashFill lineage (the .sl files of
               ellisk42/ec, data/sygus): 109 tasks. A string is the sequence of its character
               codes, and the constants of a task's grammar are left out. About two thirds of
               a task's examples are rows (3 to 8 of them) and the rest are held out.
  1darc.sexp   1D-ARC (Xu, Khalil and Sanner 2024): 900 tasks in 18 families of 50, each a
               row of a grid as a sequence of colours. The 3 training pairs are rows and the
               test pair is held out.

The files are the ones that docs/datasets/ and docs/reflection_datasets/ measured on, byte for
byte, and gates/public/SHA256SUMS holds their sums. The List Function 250 asks not to be
republished, so the task files are made here and not kept under git.
"""
import glob
import json
import os
import re
import sys

data, out_dir = sys.argv[1], sys.argv[2]
os.makedirs(out_dir, exist_ok=True)


def lisp(v):
    if isinstance(v, bool):
        return "t" if v else "nil"
    if isinstance(v, list):
        return "(" + " ".join(lisp(x) for x in v) + ")"
    return str(int(v))


def write_task(out, head, params, returns, rows, given):
    """One task form: the first GIVEN of ROWS as its rows, the others held out."""
    out.write("(:name %s\n  :params (%s)\n  :returns %s\n" % (head, params, returns))
    out.write("  :rows (%s)\n  :held-out (%s))\n" % ("\n     ".join(rows[:given]), "\n     ".join(rows[given:])))


def lf250(src, path):
    with open(path, "w") as out:
        for k in range(1, 251):
            d = json.load(open(os.path.join(src, "c%03d_1.json" % k)))
            rows = ["((%s) %s)" % (lisp(e["i"]), lisp(e["o"])) for e in d["data"]]
            # the paper's three groups: 80 functions for people and models, 20 more, and the rest
            family = 1 if k <= 80 else 2 if k <= 100 else 3
            write_task(out, "c%03d :family %d" % (k, family), "(x0 (:seq :int))", "(:seq :int)", rows, 8)
    return 250


def eclist(src, path):
    types = {"list-of-int": "(:seq :int)", "int": ":int", "list-of-bool": "(:seq :bool)", "bool": ":bool"}
    tasks = json.load(open(src))
    with open(path, "w") as out:
        for k, t in enumerate(tasks):
            family = re.sub(r"[^a-z0-9-]+", "-", t["name"].split(" with")[0].lower()).strip("-")
            rows = ["((%s) %s)" % (lisp(e["i"]), lisp(e["o"])) for e in t["examples"]]
            write_task(out, 'ec%03d :family %s :made-from "%s"' % (k, family, t["name"]),
                       "(x0 %s)" % types[t["type"]["input"]], types[t["type"]["output"]], rows, 10)
    return len(tasks)


TOKEN = re.compile(r'"(?:\\.|[^"\\])*"|\(|\)|;[^\n]*|[^\s()";]+')


def read_sl(text):
    """The forms of a SyGuS file, as nested lists of ("STR", string) and ("SYM", name)."""
    tokens = [t for t in TOKEN.findall(text) if not t.startswith(";")]
    pos = 0

    def walk():
        nonlocal pos
        token = tokens[pos]
        pos += 1
        if token == "(":
            items = []
            while pos < len(tokens) and tokens[pos] != ")":
                items.append(walk())
            if pos < len(tokens):
                pos += 1
            return items
        if token.startswith('"') and token.endswith('"'):
            return ("STR", token[1:-1].replace('\\"', '"').replace("\\\\", "\\"))
        return ("SYM", token)

    forms = []
    while pos < len(tokens):
        forms.append(walk())
    return forms


def sl_value(item):
    """A SyGuS constant as a value and its type. A string is its character codes."""
    kind, value = item
    if kind == "STR":
        return "(" + " ".join(str(ord(ch)) for ch in value) + ")", "(:seq :int)"
    if value in ("true", "false"):
        return ("t" if value == "true" else "nil"), ":bool"
    return str(int(value)), ":int"


def sl_examples(forms):
    """The examples of a SyGuS file, each (arguments, result), in the order of the file and
    without repeats; or None when the file states its function some other way than by examples."""
    examples = []
    for form in forms:
        if not isinstance(form, list) or not form:
            continue
        if form[0] == ("SYM", "synth-fun"):
            if len(form) > 1 and form[1] != ("SYM", "f"):
                return None
        elif form[0] == ("SYM", "constraint") and len(form) >= 2 and isinstance(form[1], list):
            eq = form[1]
            if len(eq) == 3 and eq[0] == ("SYM", "=") and isinstance(eq[1], list) and eq[1]:
                arguments, result = tuple(eq[1][1:]), eq[2]
                if any(isinstance(a, list) for a in arguments) or isinstance(result, list):
                    return None
                if (arguments, result) not in examples:
                    examples.append((arguments, result))
    return examples


def sygus(src, path):
    written = 0
    with open(path, "w") as out:
        for name in sorted(os.listdir(src)):
            if not name.endswith(".sl"):
                continue
            examples = sl_examples(read_sl(open(os.path.join(src, name), errors="replace").read()))
            if examples is None or len(examples) < 4:
                continue
            rows, signatures = [], set()
            try:
                for arguments, result in examples:
                    inputs = [sl_value(a) for a in arguments]
                    output = sl_value(result)
                    signatures.add((tuple(t for _, t in inputs), output[1]))
                    rows.append("((%s) %s)" % (" ".join(v for v, _ in inputs), output[0]))
            except ValueError:
                continue
            if len(signatures) != 1:
                continue
            (param_types, returns), = signatures
            given = max(3, min(8, (2 * len(rows)) // 3))
            if len(rows) - given < 1:
                given = len(rows) - 1
            task = re.sub(r"[^a-z0-9-]+", "-", os.path.splitext(name)[0].lower()).strip("-")
            write_task(out, "%s :family sygus-pbe" % task,
                       " ".join("(x%d %s)" % (i, t) for i, t in enumerate(param_types)), returns, rows, given)
            written += 1
    return written


def one_d_arc(src, path):
    def number(file):
        m = re.search(r"_(\d+)$", os.path.splitext(os.path.basename(file))[0])
        return (int(m.group(1)) if m else 10 ** 9, os.path.basename(file))

    def pair(e):  # a grid of one row is written as that row
        return "((%s) %s)" % (lisp(e["input"][0]), lisp(e["output"][0]))

    written = 0
    with open(path, "w") as out:
        for family in sorted(d for d in os.listdir(src) if os.path.isdir(os.path.join(src, d))):
            for file in sorted(glob.glob(os.path.join(src, family, "*.json")), key=number)[:50]:
                d = json.load(open(file))
                rows = [pair(e) for e in d["train"]]
                task = os.path.splitext(os.path.basename(file))[0].replace("_", "-")
                write_task(out, "%s :family %s" % (task, family.replace("_", "-")),
                           "(x0 (:seq :int))", "(:seq :int)", rows + [pair(e) for e in d["test"]], len(rows))
                written += 1
    return written


for name, make, source in (("lf250", lf250, "lf250/json"),
                           ("eclist", eclist, "ec/data/list_tasks.json"),
                           ("sygus", sygus, "ec/data/sygus"),
                           ("1darc", one_d_arc, "1darc/dataset")):
    print("%s.sexp: %d tasks" % (name, make(os.path.join(data, source), os.path.join(out_dir, name + ".sexp"))))
