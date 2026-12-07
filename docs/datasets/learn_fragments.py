"""A plain learner of library fragments from the programs a search returned.

    python3 learn_fragments.py OUT-LIBRARY KEEP RESULT-FILE... [inline=LIBRARY-FILE ...]

Reads the programs of the tasks that the kernel accepted (verdict sound or impostor: the
learner is not shown which), takes every connected fragment of 2 or 3 calls of library
functions, with a numbered place wherever the fragment is cut or reads a parameter of the
task, counts the tasks each fragment occurs in, and keeps the KEEP fragments with the largest
(tasks x (calls - 1)) among those that occur in 2 tasks or more. Nothing is tuned.
With inline=FILE, names defined in FILE are first written out as their bodies.
"""
import re
import sys
from gen_common import seqlib, L, I, OPSIG, names_in_scope, lisp_type

BASE = set(names_in_scope())


def read_sexp(text):
    tokens = re.findall(r"\(|\)|[^\s()]+", text)
    pos = 0

    def parse():
        nonlocal pos
        tok = tokens[pos]
        pos += 1
        if tok == "(":
            out = []
            while tokens[pos] != ")":
                out.append(parse())
            pos += 1
            return out
        return tok
    return parse()


def load_defs(path):
    defs = {}
    for line in open(path):
        if not line.startswith("(:name"):
            continue
        form = read_sexp(line)
        d = dict(zip(form[0::2], form[1::2]))
        defs[d[":name"]] = ([p[0] for p in d[":params"]], d[":program"])
    return defs


def inline(term, defs):
    if isinstance(term, str):
        return term
    args = [inline(a, defs) for a in term[1:]]
    if term[0] in defs:
        params, body = defs[term[0]]
        binding = dict(zip(params, args))

        def sub(t):
            if isinstance(t, str):
                return binding.get(t, t)
            return [t[0]] + [sub(a) for a in t[1:]]
        return inline(sub(body), defs)
    return [term[0]] + args


def is_call(t):
    return isinstance(t, list) and t and t[0] in BASE


def fragments(node, most):
    """Fragments rooted at NODE with at most MOST calls: lists of (shape, calls), where a shape
    is a nested tuple whose cut places are ('?', key): key is a parameter name, or a fresh id."""
    fresh = [0]

    def expand(t, budget):
        # returns list of (shape, calls used)
        name, args = t[0], t[1:]
        options = [[]]
        used = [1]
        for a in args:
            choices = []
            if isinstance(a, str) and re.fullmatch(r"[a-z]+\d*", a) and not re.fullmatch(r"v\d+", a):
                choices.append((("?", a), 0))            # a parameter of the task: a tied place
            else:
                fresh[0] += 1
                choices.append((("?", "cut%d" % fresh[0]), 0))
                if is_call(a) and budget > 1:
                    choices += expand(a, budget - 1)
            new_options, new_used = [], []
            for opt, u in zip(options, used):
                for shape, calls in choices:
                    if u + calls <= budget:
                        new_options.append(opt + [shape])
                        new_used.append(u + calls)
            options, used = new_options, new_used
        return [((name,) + tuple(opt), u) for opt, u in zip(options, used)]

    return [(s, c) for s, c in expand(node, most) if c >= 2]


def canonical(shape):
    """The shape with its places numbered in order of first appearance, and their types."""
    order, types = {}, {}

    def walk(t, want):
        if t[0] == "?":
            if t[1] not in order:
                order[t[1]] = "a%d" % len(order)
                types[order[t[1]]] = want
            return order[t[1]]
        argtypes = OPSIG[t[0]][0]
        return "(" + " ".join([t[0]] + [walk(a, ty) for a, ty in zip(t[1:], argtypes)]) + ")"
    text = walk(shape, None)
    return text, tuple(sorted(types.items())), OPSIG[shape[0]][1]


def all_nodes(t, out):
    if isinstance(t, list):
        if is_call(t):
            out.append(t)
        for a in t[1:]:
            all_nodes(a, out)
    return out


out_path, keep = sys.argv[1], int(sys.argv[2])
defs = {}
files = []
for a in sys.argv[3:]:
    if a.startswith("inline="):
        defs.update(load_defs(a[7:]))
    else:
        files.append(a)
counts, programs = {}, 0
for path in files:
    for line in open(path):
        head, _, program, _ = [p.strip() for p in line.split(" | ")]
        if head.split()[2] not in ("sound", "impostor") or not program:
            continue
        programs += 1
        term = inline(read_sexp(program), defs)
        found = set()
        for node in all_nodes(term, []):
            for shape, calls in fragments(node, 3):
                text, params, ret = canonical(shape)
                if None in dict(params).values():
                    continue
                found.add((text, params, ret, calls))
        for f in found:
            counts[f] = counts.get(f, 0) + 1
ranked = sorted(((n * (f[3] - 1), n, f) for f, n in counts.items() if n >= 2),
                key=lambda r: (-r[0], -r[1], r[2][0]))
with open(out_path, "w") as out:
    out.write(";;; Fragments learned by learn_fragments.py from %d accepted programs.\n" % programs)
    for k, (score, n, (text, params, ret, calls)) in enumerate(ranked[:keep]):
        out.write("(:name f%02d :params (%s) :returns %s :program %s :origin :learned :note \"tasks %d, calls %d\")\n" % (
            k, " ".join("(%s %s)" % (p, lisp_type(t)) for p, t in params), lisp_type(ret), text, n, calls))
print("%d accepted programs, %d fragments in 2 tasks or more, %d kept" % (programs, len(ranked), min(keep, len(ranked))))
for score, n, f in ranked[:8]:
    print("   %3d tasks  %s" % (n, f[0]))
