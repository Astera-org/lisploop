"""What is there to learn across the tasks of a benchmark? Measured on its truth programs.

    python3 -I corpus_structure.py NAME=KIND:PATH ...
      KIND  seqlib   a v2 task file with :made-from "f(g(xs))" terms
            sexp     a file with one program to a line, after a tab (S-expressions)
            library  a v2 library file (:program S-expressions)
            arcdsl   Hodel's solvers.py (parsed, never run)

Every program is read as a tree whose nodes are operator names and leaves. Variables are one
leaf token, bound variables another, integers other than 0 and 1 a third. The programs are
split in two halves by their place in the file. Each half is scored by models counted on the
other half:
  uniform    every token as likely as any other: log2 of the number of distinct tokens
  unigram    a token by how often it is used
  context    a token given its parent and its place among the parent's arguments
The gap between uniform and context, in bits for a program, is the logarithm of the work an
ideal learned ordering of that form could save over a blind enumeration of the same grammar.
Fragments: connected pieces of 2 or 3 operators with holes, counted on one half; the 24 with
the largest (programs x (operators - 1)) among those in 2 programs or more are then matched
greedily on the other half, and the share of operator nodes they would save is reported.
"""
import ast
import math
import re
import sys
from collections import Counter, defaultdict


# ---------------------------------------------------------------- readers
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


def leaf_token(tok):
    if re.fullmatch(r"-?\d+", tok):
        return tok if tok in ("0", "1") else "INT"
    if re.fullmatch(r"\$\d+|v\d+", tok):
        return "BOUND"
    if re.fullmatch(r"x\d+|xs|ys|I|a\d+", tok):
        return "VAR"
    return tok


def tree_of_sexp(s):
    """(head, child, ...) for an application; a string for a leaf."""
    if isinstance(s, str):
        return leaf_token(s)
    if not s:
        return "NIL"
    head = s[0]
    if head == "lambda":
        body = s[-1]
        return ("lambda", tree_of_sexp(body))
    if isinstance(head, list):
        return ("apply",) + tuple(tree_of_sexp(a) for a in s)
    if len(s) == 1:
        return leaf_token(head)
    return (head,) + tuple(tree_of_sexp(a) for a in s[1:])


def read_seqlib(path):
    out = []
    for m in re.finditer(r':made-from "([^"]*)"', open(path).read()):
        text = m.group(1).replace(" ", "")
        text = re.sub(r"([a-z_0-9]+)\(", r"(\1 ", text).replace(",", " ")
        out.append(tree_of_sexp(read_sexp(text)))
    return out


def read_lines(path):
    return [tree_of_sexp(read_sexp(line.split("\t", 1)[1])) for line in open(path) if "\t" in line]


def read_library(path):
    out = []
    for line in open(path):
        if line.startswith("(:name"):
            form = read_sexp(line)
            out.append(tree_of_sexp(form[form.index(":program") + 1]))
    return out


def read_arcdsl(path):
    module = ast.parse(open(path).read())
    out = []
    for fn in module.body:
        if not isinstance(fn, ast.FunctionDef):
            continue
        env = {}

        def build(node):
            if isinstance(node, ast.Call):
                head = node.func.id if isinstance(node.func, ast.Name) else "apply"
                kids = tuple(build(a) for a in node.args)
                if head in env:                      # a call of a value built earlier
                    return ("apply", env[head]) + kids
                return (head,) + kids
            if isinstance(node, ast.Name):
                return env.get(node.id, leaf_token(node.id))
            if isinstance(node, ast.Constant):
                return leaf_token(str(node.value))
            if isinstance(node, ast.Tuple):
                return ("tuple",) + tuple(build(e) for e in node.elts)
            if isinstance(node, ast.UnaryOp):
                return "INT"
            return "OTHER"
        tree = None
        for stmt in fn.body:
            if isinstance(stmt, ast.Assign) and isinstance(stmt.targets[0], ast.Name):
                env[stmt.targets[0].id] = build(stmt.value)
            elif isinstance(stmt, ast.Return):
                tree = build(stmt.value)
        if tree is not None and not isinstance(tree, str):
            out.append(tree)
    return out


READERS = {"seqlib": read_seqlib, "sexp": read_lines, "library": read_library, "arcdsl": read_arcdsl}


# ---------------------------------------------------------------- measures
def tokens_with_context(tree, parent="ROOT", place=0, out=None):
    if out is None:
        out = []
    head = tree if isinstance(tree, str) else tree[0]
    out.append((head, parent, place))
    if not isinstance(tree, str):
        for k, child in enumerate(tree[1:]):
            tokens_with_context(child, head, k, out)
    return out


def operators(tree):
    return 0 if isinstance(tree, str) else 1 + sum(operators(c) for c in tree[1:])


def depth(tree):
    return 0 if isinstance(tree, str) else 1 + max(depth(c) for c in tree[1:])


def fragments_at(tree, most):
    """Pieces rooted at TREE with 2..MOST operators; a cut is the leaf '?'. Leaves stay."""
    def expand(t, budget):
        options = [((), 1)]
        for child in t[1:]:
            choices = [("?", 0)] if not isinstance(child, str) else [(child, 0), ("?", 0)]
            if not isinstance(child, str) and budget > 1:
                choices += expand(child, budget - 1)
            options = [(kids + (shape,), used + n) for kids, used in options for shape, n in choices
                       if used + n <= budget]
        return [((t[0],) + kids, used) for kids, used in options]
    return [(shape, n) for shape, n in expand(tree, most) if n >= 2]


def subtrees(tree, out):
    if not isinstance(tree, str):
        out.append(tree)
        for c in tree[1:]:
            subtrees(c, out)
    return out


def matches(shape, tree):
    if shape == "?":
        return True
    if isinstance(shape, str) or isinstance(tree, str):
        return shape == tree
    return (shape[0] == tree[0] and len(shape) == len(tree)
            and all(matches(s, t) for s, t in zip(shape[1:], tree[1:])))


def saved_by(tree, library):
    """Operator nodes saved in TREE by rewriting greedily with LIBRARY (largest pieces first)."""
    if isinstance(tree, str):
        return 0
    for shape, n in library:
        if matches(shape, tree):
            def holes(s, t):
                if s == "?":
                    return saved_by(t, library)
                if isinstance(s, str):
                    return 0
                return sum(holes(a, b) for a, b in zip(s[1:], t[1:]))
            return (n - 1) + holes(shape, tree)
    return sum(saved_by(c, library) for c in tree[1:])


def measure(name, programs):
    sizes = sorted(operators(p) for p in programs)
    halves = [programs[0::2], programs[1::2]]
    vocab = {tok for p in programs for tok, _, _ in tokens_with_context(p)}
    V = len(vocab)
    bits = defaultdict(float)
    nodes = 0
    covered = saved = ops_total = 0
    per_program = []
    for test, train in ((halves[0], halves[1]), (halves[1], halves[0])):
        uni, ctx, ctx_total = Counter(), Counter(), Counter()
        for p in train:
            for tok, parent, place in tokens_with_context(p):
                uni[tok] += 1
                ctx[(parent, place, tok)] += 1
                ctx_total[(parent, place)] += 1
        n_uni = sum(uni.values())
        p1 = lambda tok: (uni[tok] + 1.0 / V) / (n_uni + 1.0)
        for p in test:
            u = c = 0.0
            for tok, parent, place in tokens_with_context(p):
                nodes += 1
                u += math.log2(V)
                bits["unigram"] -= math.log2(p1(tok))
                c -= math.log2((ctx[(parent, place, tok)] + 2.0 * p1(tok))
                               / (ctx_total[(parent, place)] + 2.0))
            bits["uniform"] += u
            bits["context"] += c
            per_program.append((u, c))
        counts = Counter()
        for p in train:
            found = set()
            for node in subtrees(p, []):
                found.update(fragments_at(node, 3))
            counts.update(found)
        ranked = sorted(((n * (f[1] - 1), n, f) for f, n in counts.items() if n >= 2),
                        key=lambda r: (-r[0], -r[1], str(r[2])))[:24]
        library = sorted((f for _, _, f in ranked), key=lambda f: -f[1])
        for p in test:
            s = saved_by(p, library)
            saved += s
            covered += s > 0
            ops_total += operators(p)
    n = len(programs)
    print("%-22s %5d %5.1f %4d %4d %5d | %5.2f %5.2f %5.2f | %6.1f %6.1f %6.1f | %5.1f | %4.0f%% %4.0f%%" % (
        name, n, sum(sizes) / n, sizes[n // 2], sizes[-1], V,
        bits["uniform"] / nodes, bits["unigram"] / nodes, bits["context"] / nodes,
        bits["uniform"] / n, bits["unigram"] / n, bits["context"] / n,
        (bits["uniform"] - bits["context"]) / n,
        100.0 * covered / n, 100.0 * saved / max(1, ops_total)))
    us = sorted(u for u, _ in per_program)
    cs = sorted(c for _, c in per_program)
    print("%-22s median bits a program: uniform %.1f, context %.1f" % ("", us[n // 2], cs[n // 2]))


print("%-22s %5s %5s %4s %4s %5s | %17s | %20s | %5s | %s" % (
    "corpus", "progs", "ops", "med", "max", "vocab", "bits a node: u/1/ctx", "bits a program: u/1/ctx", "gap",
    "fragments: programs touched, operators saved"))
for spec in sys.argv[1:]:
    name, rest = spec.split("=", 1)
    kind, path = rest.split(":", 1)
    measure(name, READERS[kind](path))
