"""Write the task file of the panel for symmetry and reorientation.

    python3 gates/make-symmetry-tasks.py OUTPUT-DIRECTORY

It writes symmetry.sexp, made as gates/make-tasks.py makes the composition battery: the
outputs are computed here, in Python, and the kernel is shown rows only. A task has 8 rows
and 100 held-out rows. Everything is drawn from fixed seeds, one generator to a family, so
the file is the same on every run and a family added later changes no other.

A fold or a branch task may have a few rows more than 8. On 8 rows drawn at random, a
conditional with another test or other branches often fits as well as the true one, and
which program is then returned turns on the draw: over six draws of their rows the default
search was sound on 6 to 10 of the 11 held-out fold tasks, and on 6 to 11 of the 11 branch
tasks. So each of these tasks has one row with x0 = x1, and is given further rows until no
conditional of the family's own shape (a test of one input against another or against 0 or
1, and two branches of at most one operator) fits its rows and differs from it on 3,000
further settings. That adds under one row to a task on average, and over the same six draws
the search is then sound on 10 or 11 of the 11 in both families.

The families, and what each is for. A family named as a control is drawn like the family
before it and lacks the property under test.

  Reorientation through functions that can be undone (library in scope)
    peel       F1(..Fk(core)): 1 to 3 functions that can be undone, around a core of 2 or 3
               functions. A function can be undone when it takes different sequences to
               different sequences; that is tested here on random sequences, not listed.
    blunt      control: the same, with 1 to 3 functions that cannot be undone.

  A law on sequences that has the output inside it (library in scope)
    implicit   G1(..Gk(y)) = R(xs, ys): the output y is under 1 or 2 functions that can be
               undone, at least one of which has no inverse among the library's functions,
               so the program for y is longer than the law.

  A law on integers, posed once for each of its variables (no library)
    conserved  S = k: a sum of two or three terms, each a variable or a product of two,
               equal to a constant that no row shows. Every such law of 3 to 5 variables.
    balance    S = T: the same with a term on the right and no constant.
               Every variable of a law is asked for in turn from the others, on the same
               rows: "-sum" when it stands alone in its term, and "-factor" when it is one
               of a product, so that a division is needed.

  A function that is symmetric and needs a conditional (no library)
    fold       E(lo, hi, x2), where lo and hi are the smaller and the larger of x0 and x1;
               and E(|x0|, x1). E is every expression of at most one operator that is not
               itself symmetric.
    branch     control: (if (< x0 x1) E1 E2) with two unrelated expressions of that size.
    fold-seq   the same E of lo and hi, element by element over two sequences of one
               length, and over each element and its neighbour.

  A symmetry along the positions of the output (no library)
    step       y[i] = T(y[i-1], xs[i]): each element from the one before and the input.
    recur      y[i] = T(y[i-1], d), n elements from a start: no input sequence at all.
    reflect    xs followed by its reverse under a map; the reverse of xs under a map; and
               the reverse followed by xs under a map.
    period     xs, then xs under a map, and for three copies under the map twice.

  A symmetry between rows (library in scope)
    paired     a composition of 2 or 3 functions that commutes with reversing or negating
               its input: 4 rows, and the same 4 with the input reversed or negated.
    unpaired   control: the same function and the same first 4 rows, with 4 more rows
               drawn like them.

Each task has a group. The tasks of one law share a group, and so do a paired task and
its control. Groups alternate between the half that is held out and the half that is kept
for whatever a later arm learns, as the battery's tasks do.
"""
import itertools
import os
import random
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True   # leave no __pycache__ beside the gate scripts
sys.path.insert(0, HERE)
import seqlib  # noqa: E402
from seqlib import L, I, OPFN, OPSIG  # noqa: E402

ROWS, HELD_OUT = 8, 100


# ------------------------------------------------------------------ writing
def lisp(value):
    if isinstance(value, tuple):
        return "(" + " ".join(lisp(v) for v in value) + ")"
    return str(value)


def lisp_type(t):
    return "(:seq :int)" if t == L else ":int"


def write_rows(out, key, rows):
    out.write("  %s (" % key)
    out.write("\n     ".join("((%s) %s)" % (" ".join(lisp(a) for a in args), lisp(y))
                             for args, y in rows))
    out.write(")\n")


def write_task(out, number, task):
    out.write('(:name sym-%04d :family %s :group %d :held %s :scope %s\n  :made-from "%s"\n' % (
        number, task["family"], task["group"], "t" if task["held"] else "nil",
        ":library" if task["uses"] is not None else ":none", task["made_from"]))
    if task["uses"] is not None:
        out.write("  :uses (%s)\n" % " ".join(task["uses"]))
    out.write("  :params (%s)\n  :returns %s\n" % (
        " ".join("(%s %s)" % (name, lisp_type(t)) for name, t in task["params"]),
        lisp_type(task["returns"])))
    write_rows(out, ":rows", task["rows"])
    write_rows(out, ":held-out", task["held_out"])
    out.write(")\n")


def distinct_outputs(rows):
    return len(set(y for _, y in rows))


# ------------------------------------------------------------------ the library in scope
def names_in_scope():
    """The functions of gates/library.sexp: those the kernel found, which a task may use."""
    text = open(os.path.join(HERE, "library.sexp")).read()
    return re.findall(r"^\(:name (\S+)", text, re.M)


def unary_maps(names):
    return [n for n in names if OPSIG[n] == ((L,), L)]


def undoable(names):
    """The functions from a sequence to a sequence that take different sequences to
    different sequences, on 3,000 random sequences of 0 to 8 elements."""
    rng = random.Random("which functions can be undone")
    samples = set(seqlib.rand_list(rng, 0, 8, 9) for _ in range(3000))
    return [n for n in unary_maps(names)
            if len(set(OPFN[n](s) for s in samples)) == len(samples)]


# The inverse of each such function, for computing the output of an implicit law. Each is
# checked where it is used: the function applied to what its inverse gives must be what the
# inverse was given, or the draw is thrown away.
INVERSE = {
    "inc_all": OPFN["dec_all"],
    "dec_all": OPFN["inc_all"],
    "neg_all": OPFN["neg_all"],
    "reverse": OPFN["reverse"],
    "shift1": lambda xs: xs[-1:] + xs[:-1],
    "running_sum": lambda xs: tuple(b - a for a, b in zip((0,) + xs, xs)),
    "dbl_all": lambda xs: tuple(x // 2 for x in xs),
}


def without_inverse_in(names, functions):
    """Those of FUNCTIONS that no single function among NAMES undoes."""
    rng = random.Random("which inverses the library has")
    samples = [seqlib.rand_list(rng, 0, 8, 9) for _ in range(300)]
    return [f for f in functions
            if not any(all(OPFN[g](OPFN[f](s)) == s for s in samples)
                       for g in unary_maps(names))]


# ------------------------------------------------------------------ compositions
def sequence_rows(term, env):
    leaves = sorted(set(seqlib.term_leaves(term)))
    column = seqlib.eval_term(term, env)
    return [(tuple(env[leaf][r] for leaf in leaves), column[r]) for r in range(len(column))]


def sound_composition(term, env):
    """seqlib's test of a task, and one more: no part of TERM has the column of a part of
    its own, as neg_all(neg_all(ys)) has that of ys. The task would be a smaller term's."""
    def parts_differ(t):
        if isinstance(t, str):
            return True
        inner = [seqlib.eval_term(u, env) for a in t[1:] for u, _ in seqlib.subterms(a)]
        return seqlib.eval_term(t, env) not in inner and all(parts_differ(a) for a in t[1:])
    return seqlib.nondegenerate(term, env) and parts_differ(term)


def composition_task(rng, family, term, env, made_from=None):
    leaves = sorted(set(seqlib.term_leaves(term)))
    held_env = seqlib.make_inputs(rng, ["xs", "ys"], rows=HELD_OUT)
    return dict(family=family, made_from=made_from or seqlib.term_str(term),
                uses=seqlib.term_ops(term), params=[(leaf, L) for leaf in leaves],
                returns=seqlib.term_type(term), rows=sequence_rows(term, env),
                held_out=sequence_rows(term, held_env))


def chains(family, outer, names, each):
    """EACH tasks for every pair (k, m): k functions drawn from OUTER around a core of m."""
    rng = random.Random("family " + family)
    tasks, seen = [], set()
    for k in (1, 2, 3):
        for m in (2, 3):
            made = 0
            while made < each:
                term = seqlib.random_term(rng, m, names, want=L)
                if term is None:
                    continue
                for _ in range(k):
                    term = (rng.choice(outer), term)
                env = seqlib.make_inputs(rng, ["xs", "ys"], rows=ROWS)
                if seqlib.term_str(term) in seen or not sound_composition(term, env):
                    continue
                seen.add(seqlib.term_str(term))
                tasks.append(composition_task(rng, family, term, env))
                made += 1
    return tasks


def implicit(names, can_undo, hard, each):
    """EACH tasks for every pair (k, m): y under k functions, equal to a term of m."""
    rng = random.Random("family implicit")
    tasks, seen = [], set()

    def solve(chain, column):
        """The y with G1(..Gk(y)) equal to each value of COLUMN, or None."""
        ys = []
        for value in column:
            y = value
            for g in chain:
                y = INVERSE[g](y)
            back = y
            for g in reversed(chain):
                back = OPFN[g](back)
            if back != value:
                return None
            ys.append(y)
        return tuple(ys)

    for k in (1, 2):
        for m in (1, 2, 3):
            made = 0
            while made < each:
                chain = [rng.choice(can_undo) for _ in range(k)]
                right = seqlib.random_term(rng, m, names, want=L)
                # a function at the head of both sides would cancel
                if (right is None or not any(g in hard for g in chain)
                        or chain[0] == right[0]):
                    continue
                env = seqlib.make_inputs(rng, ["xs", "ys"], rows=ROWS)
                held_env = seqlib.make_inputs(rng, ["xs", "ys"], rows=HELD_OUT)
                text = "%sy%s = %s" % ("".join(g + "(" for g in chain), ")" * k,
                                       seqlib.term_str(right))
                ys = solve(chain, seqlib.eval_term(right, env))
                held_ys = solve(chain, seqlib.eval_term(right, held_env))
                if text in seen or ys is None or held_ys is None:
                    continue
                # the output is neither constant nor the column of a part of the right side
                parts = [seqlib.eval_term(u, env) for u, _ in seqlib.subterms(right)]
                if not sound_composition(right, env) or len(set(ys)) < 3 or ys in parts:
                    continue
                seen.add(text)
                leaves = sorted(set(seqlib.term_leaves(right)))
                tasks.append(dict(
                    family="implicit", made_from=text, uses=chain + seqlib.term_ops(right),
                    params=[(leaf, L) for leaf in leaves], returns=L,
                    rows=[(tuple(env[leaf][r] for leaf in leaves), ys[r])
                          for r in range(ROWS)],
                    held_out=[(tuple(held_env[leaf][r] for leaf in leaves), held_ys[r])
                              for r in range(HELD_OUT)]))
                made += 1
    return tasks


# ------------------------------------------------------------------ laws on integers
def product(values):
    out = 1
    for v in values:
        out *= v
    return out


def laws(hidden):
    """Every law of the shape, and for each one task for every variable. With HIDDEN the right
    side is a constant that no row shows; without, it is a term. The left side is a sum of
    two or three terms, the first of them added and each of the others added or subtracted."""
    family = "conserved" if hidden else "balance"
    rng = random.Random("family " + family)
    tasks, seen, group = [], set(), 0
    shapes_and_signs = [(list(left), [1] + list(signs), right)
                        for n in (2, 3)
                        for left in itertools.product([1, 2], repeat=n)
                        for signs in itertools.product([1, -1], repeat=n - 1)
                        for right in ([0] if hidden else [1, 2])]
    for left, signs, right in shapes_and_signs:
        shapes = left + ([right] if right else [])
        # three to five variables; a variable alone on the left, to compute a row from; and
        # a product somewhere, so that some variable needs a division
        if not 3 <= sum(shapes) <= 5 or 1 not in left or 2 not in shapes:
            continue
        key = (tuple(sorted(zip(signs, left))), right)
        if hidden:   # S = k and -S = -k are one law
            key = min(key, (tuple(sorted((-s, n) for s, n in zip(signs, left))), right))
        if key in seen:
            continue
        constant = rng.choice([c for c in range(-20, 21) if abs(c) > 1]) if hidden else None
        names = iter("abcde")
        terms = [[next(names) for _ in range(n)] for n in shapes]   # the right side is last
        free = next(t[0] for t in terms[:len(left)] if len(t) == 1)
        free_sign = signs[[t[0] for t in terms].index(free)]
        variables = [v for t in terms for v in t]

        def row():
            values = {v: (rng.choice([c for c in range(-9, 10) if c]) if len(t) == 2
                          else rng.randint(-9, 9))
                      for t in terms for v in t if v != free}
            values[free] = 0
            total = sum(s * product(values[v] for v in t) for s, t in zip(signs, terms))
            goal = constant if hidden else product(values[v] for v in terms[-1])
            values[free] = free_sign * (goal - total)
            return values

        given = [row() for _ in range(ROWS)]
        held = [row() for _ in range(HELD_OUT)]
        while any(len(set(r[v] for r in given)) < 3 for v in variables):
            given = [row() for _ in range(ROWS)]
        seen.add(key)
        text = " ".join(("- " if s < 0 else "+ " if i else "") + "*".join(t)
                        for i, (s, t) in enumerate(zip(signs, terms[:len(left)])))
        text += " = " + (str(constant) if hidden else "*".join(terms[-1]))
        for wanted in variables:
            others = [v for v in variables if v != wanted]
            alone = any(t == [wanted] for t in terms)
            tasks.append(dict(
                family="%s-%s" % (family, "sum" if alone else "factor"), group=group,
                made_from="%s, for %s" % (text, wanted), uses=None,
                params=[("x%d" % i, I) for i in range(len(others))], returns=I,
                rows=[(tuple(r[v] for v in others), r[wanted]) for r in given],
                held_out=[(tuple(r[v] for v in others), r[wanted]) for r in held]))
        group += 1
    return tasks


# ------------------------------------------------------------------ small expressions
def expressions(leaves, most):
    """Every expression of at most MOST operators of + - * over LEAVES, smallest first."""
    by_size = [list(leaves)]
    for n in range(1, most + 1):
        by_size.append([(op, a, b) for k in range(n) for a in by_size[k]
                        for b in by_size[n - 1 - k] for op in "+-*"])
    return [e for level in by_size for e in level]


def value(e, env):
    if isinstance(e, tuple):
        a, b = value(e[1], env), value(e[2], env)
        return a + b if e[0] == "+" else a - b if e[0] == "-" else a * b
    return env.get(e, e)


def show(e, top=True):
    if isinstance(e, tuple):
        text = "%s %s %s" % (show(e[1], False), e[0], show(e[2], False))
        return text if top else "(" + text + ")"
    return str(e)


def uses(e, leaf):
    return e == leaf or (isinstance(e, tuple) and (uses(e[1], leaf) or uses(e[2], leaf)))


def as_functions(candidates, names, keep):
    """Those of CANDIDATES that KEEP accepts, one for each function: two expressions that
    agree on 60 random settings of NAMES count as one, and the first is kept."""
    rng = random.Random("settings for " + " ".join(names))
    settings = [{n: rng.randint(-9, 9) for n in names} for _ in range(60)]
    chosen, seen = [], set()
    for e in candidates:
        column = tuple(value(e, s) for s in settings)
        if column not in seen and len(set(column)) > 1 and keep(e, settings):
            seen.add(column)
            chosen.append(e)
    return chosen


def conditionals(names, pool, more=lambda s: s):
    """Every (if (< u v) a b) with u and v among NAMES, 0 and 1, and with a and b in POOL, as
    a function of a setting. MORE adds to a setting what the expressions of POOL read."""
    sides = list(names) + [0, 1]
    return [lambda s, u=u, v=v, a=a, b=b: (value(a, more(s)) if value(u, s) < value(v, s)
                                            else value(b, more(s)))
            for u in sides for v in sides if u != v for a in pool for b in pool]


def scalar_task(rng, family, made_from, names, fn, accept=lambda rows: True, rivals=()):
    """A task on integer inputs NAMES whose output FN computes from a setting of them.

    RIVALS are other functions of a setting. A task starts with 8 rows, and is given further
    rows until every rival that fits its rows also gives the task's own output on 3,000
    settings drawn like the rows: a setting on which one of them does not is kept as a row."""
    def draw(count):
        rows = []
        for _ in range(count):
            s = {n: rng.randint(-9, 9) for n in names}
            rows.append((tuple(s[n] for n in names), fn(s)))
        return rows
    while True:
        rows = draw(ROWS)
        if distinct_outputs(rows) >= 3 and accept(rows):
            break
    left = [r for r in rivals if all(r(dict(zip(names, args))) == y for args, y in rows)]
    for _ in range(3000 if left else 0):
        s = {n: rng.randint(-9, 9) for n in names}
        y = fn(s)
        if any(r(s) != y for r in left):
            rows.append((tuple(s[n] for n in names), y))
            left = [r for r in left if r(s) == y]
    return dict(family=family, made_from=made_from, uses=None,
                params=[(n, I) for n in names], returns=I, rows=rows,
                held_out=draw(HELD_OUT))


def both_sides(test):
    """Accept 8 rows when at least 3 pass TEST and at least 3 fail it."""
    return lambda rows: 3 <= sum(1 for args, _ in rows if test(args)) <= len(rows) - 3


def with_a_tie(test, tells=lambda args: True):
    """Accept 8 rows when BOTH-SIDES accepts them and one of them has x0 = x1 and passes
    TELLS. A row drawn at random has x0 = x1 once in 19 times, and without such a row the
    given rows cannot say which branch a conditional on x0 < x1 takes there."""
    sides = both_sides(test)
    return lambda rows: sides(rows) and any(args[0] == args[1] and tells(args)
                                            for args, _ in rows)


def swapped(e):
    if isinstance(e, tuple):
        return (e[0], swapped(e[1]), swapped(e[2]))
    return {"lo": "hi", "hi": "lo"}.get(e, e)


def folds():
    """Every E of at most one operator over lo, hi and x2 that reads lo or hi and is not
    symmetric in them; and every such E over |x0| and x1 that is not even in x0 anyway."""
    rng = random.Random("family fold")
    tasks = []

    def asymmetric(e, settings):
        return ((uses(e, "lo") or uses(e, "hi"))
                and any(value(e, s) != value(swapped(e), s) for s in settings))

    for e in as_functions(expressions(["lo", "hi", "x2"], 1), ["lo", "hi", "x2"], asymmetric):
        names = ["x0", "x1"] + (["x2"] if uses(e, "x2") else [])
        tasks.append(scalar_task(
            rng, "fold", "%s, where lo, hi = min, max of x0, x1" % show(e), names,
            lambda s, e=e: value(e, dict(s, lo=min(s["x0"], s["x1"]), hi=max(s["x0"], s["x1"]))),
            with_a_tie(lambda args: args[0] < args[1]),
            conditionals(names, expressions(names, 1))))

    def needs_the_fold(e, settings):
        return uses(e, "a") and any(value(e, s) != value(e, dict(s, a=-s["a"]))
                                    for s in settings)

    for e in as_functions(expressions(["a", "x1"], 1), ["a", "x1"], needs_the_fold):
        names = ["x0"] + (["x1"] if uses(e, "x1") else [])
        tasks.append(scalar_task(
            rng, "fold", "%s, where a = |x0|" % show(e), names,
            lambda s, e=e: value(e, dict(s, a=abs(s["x0"]))),
            both_sides(lambda args: args[0] < 0),
            conditionals(names, expressions(names + ["-x0"], 1),
                         lambda s: dict(s, **{"-x0": -s["x0"]}))))
    return tasks


def branches(count):
    """COUNT conditionals on x0 < x1 whose two branches are unrelated expressions."""
    rng = random.Random("family branch")
    names = ["x0", "x1", "x2"]
    pool = as_functions(expressions(names, 1), names, lambda e, settings: True)
    settings = [{n: rng.randint(-9, 9) for n in names} for _ in range(60)]
    tasks, seen = [], set()
    while len(tasks) < count:
        a, b = rng.choice(pool), rng.choice(pool)
        mirror = {"x0": "x1", "x1": "x0"}
        flip = lambda e: (e[0], flip(e[1]), flip(e[2])) if isinstance(e, tuple) else mirror.get(e, e)
        # the branches differ on each side of the test, and neither is the other with the
        # inputs exchanged
        if ((show(a), show(b)) in seen
                or not any(s["x0"] < s["x1"] and value(a, s) != value(b, s) for s in settings)
                or not any(s["x0"] >= s["x1"] and value(a, s) != value(b, s) for s in settings)
                or all(value(b, s) == value(flip(a), s) for s in settings)):
            continue
        seen.add((show(a), show(b)))
        used = [n for n in names if n in ("x0", "x1") or uses(a, n) or uses(b, n)]

        def differ(args, a=a, b=b, used=used):
            s = dict(zip(used, args))
            return value(a, s) != value(b, s)
        # Where x0 = x1 the two branches give different values, unless they never do there.
        # One given row shows which of them the task takes, so that the rows decide between
        # the test x0 < x1 and the test x1 < x0 with the branches exchanged. A fold task has
        # a row with x0 = x1 as well, where it tells nothing: its branches agree there.
        apart = any(value(a, dict(s, x1=s["x0"])) != value(b, dict(s, x1=s["x0"]))
                    for s in settings)
        tasks.append(scalar_task(
            rng, "branch", "%s if x0 < x1, else %s" % (show(a), show(b)), used,
            lambda s, a=a, b=b: value(a, s) if s["x0"] < s["x1"] else value(b, s),
            with_a_tie(lambda args: args[0] < args[1], differ if apart else lambda args: True),
            conditionals(used, expressions(used, 1))))
    return tasks


def fold_sequences():
    """The E of lo and hi alone, over two sequences of one length and over neighbours."""
    rng = random.Random("family fold-seq")
    tasks = []

    def asymmetric(e, settings):
        return any(value(e, s) != value(swapped(e), s) for s in settings)

    def element(e, a, b):
        return value(e, {"lo": min(a, b), "hi": max(a, b)})

    pool = as_functions(expressions(["lo", "hi"], 1), ["lo", "hi"], asymmetric)
    for k, e in enumerate(pool):
        # The halves of the panel alternate by position. The two shapes of one expression are
        # written in an order that alternates as well, so that each half has both shapes and
        # every expression. Written in one order, a half would hold one shape only.
        for shape in (("two", "neighbours") if k % 2 == 0 else ("neighbours", "two")):
            def draw(count):
                rows = []
                for _ in range(count):
                    xs = seqlib.rand_list(rng, 2, 7, 9)
                    if shape == "two":
                        ys = seqlib.rand_list(rng, len(xs), len(xs), 9)
                        rows.append(((xs, ys), tuple(element(e, a, b) for a, b in zip(xs, ys))))
                    else:
                        rows.append(((xs,), tuple(element(e, a, b) for a, b in zip(xs, xs[1:]))))
                return rows
            where = ("of xs[i], ys[i]" if shape == "two" else "of xs[i], xs[i+1]")
            tasks.append(dict(
                family="fold-seq", uses=None, returns=L,
                made_from="y[i] = %s, where lo, hi = min, max %s" % (show(e), where),
                params=[("xs", L), ("ys", L)] if shape == "two" else [("xs", L)],
                rows=draw(ROWS), held_out=draw(HELD_OUT)))
    return tasks


# ------------------------------------------------------------------ positions
LIMIT = 99999   # no output of a step or a recurrence is larger than this


def steps(count):
    """COUNT tasks y[i] = T(y[i-1], xs[i]). T has one or two operators over the element
    before (p), the input's element (e) and 1, and reads both p and e. The element before
    the first is 0, 1 or an input s."""
    rng = random.Random("family step")
    pool = as_functions(expressions(["p", "e", 1], 2), ["p", "e"],
                        lambda t, settings: uses(t, "p") and uses(t, "e")
                        and any(value(t, s) != value(t, dict(s, p=s["p"] + 1)) for s in settings)
                        and any(value(t, s) != value(t, dict(s, e=s["e"] + 1)) for s in settings))
    tasks, seen = [], set()
    while len(tasks) < count:
        t, start = rng.choice(pool), rng.choice([0, 1, "s"])
        if (show(t), start) in seen:
            continue

        flat = []   # for each row drawn, the output if p stayed at its first value

        def draw(n):
            rows = []
            for _ in range(n):
                xs = seqlib.rand_list(rng, 2, 7, 9)
                s = rng.randint(-5, 5)
                first = s if start == "s" else start
                p, ys = first, []
                for x in xs:
                    p = value(t, {"p": p, "e": x})
                    ys.append(p)
                rows.append(((xs, s) if start == "s" else (xs,), tuple(ys)))
                flat.append(tuple(value(t, {"p": first, "e": x}) for x in xs))
            return rows
        rows, held = draw(ROWS), draw(HELD_OUT)
        # the element before matters on at least half of the given rows
        if (max(abs(v) for _, ys in rows + held for v in ys) > LIMIT
                or distinct_outputs(rows) < 3
                or sum(1 for (_, ys), f in zip(rows, flat) if ys != f) < ROWS // 2):
            continue
        seen.add((show(t), start))
        tasks.append(dict(
            family="step", uses=None, returns=L, rows=rows, held_out=held,
            made_from="y[i] = %s, where p = y[i-1] and e = xs[i]; before the first, p = %s"
                      % (show(t), start),
            params=[("xs", L)] + ([("s", I)] if start == "s" else [])))
    return tasks


def recurrences(count):
    """COUNT tasks y[0] = s, y[i] = T(y[i-1], d), n elements. T has one or two operators
    over the element before (p), an input d and 1, and reads p."""
    rng = random.Random("family recur")
    pool = as_functions(expressions(["p", "d", 1], 2), ["p", "d"],
                        lambda t, settings: uses(t, "p") and isinstance(t, tuple)
                        and any(value(t, s) != value(t, dict(s, p=s["p"] + 1)) for s in settings))
    tasks, seen = [], set()
    while len(tasks) < count:
        t = rng.choice(pool)
        if show(t) in seen:
            continue
        has_d = uses(t, "d")

        def draw(count):
            rows = []
            for _ in range(count):
                n, s, d = rng.randint(2, 7), rng.randint(-5, 5), rng.randint(-5, 5)
                ys = [s]
                while len(ys) < n:
                    ys.append(value(t, {"p": ys[-1], "d": d}))
                rows.append(((n, s, d) if has_d else (n, s), tuple(ys)))
            return rows
        rows, held = draw(ROWS), draw(HELD_OUT)
        if max(abs(v) for _, ys in rows + held for v in ys) > LIMIT or distinct_outputs(rows) < 3:
            continue
        seen.add(show(t))
        tasks.append(dict(
            family="recur", uses=None, returns=L, rows=rows, held_out=held,
            made_from="y[0] = s, y[i] = %s, where p = y[i-1]; n elements" % show(t),
            params=[("n", I), ("s", I)] + ([("d", I)] if has_d else [])))
    return tasks


MAPS = [("v", lambda v: v), ("-v", lambda v: -v), ("v + 1", lambda v: v + 1),
        ("v - 1", lambda v: v - 1), ("v + v", lambda v: v + v), ("v * v", lambda v: v * v)]


def positional(family, shapes):
    """One task for each shape and each map of MAPS. A shape is a text and a function of xs
    and the map."""
    rng = random.Random("family " + family)
    tasks = []
    for text, build in shapes:
        for name, fn in MAPS:
            def draw(count):
                rows = []
                for _ in range(count):
                    xs = seqlib.rand_list(rng, 2, 5, 9)
                    rows.append(((xs,), build(xs, lambda seq: tuple(fn(v) for v in seq))))
                return rows
            tasks.append(dict(family=family, uses=None, returns=L, params=[("xs", L)],
                              made_from="%s, where m(v) = %s" % (text, name),
                              rows=draw(ROWS), held_out=draw(HELD_OUT)))
    return tasks


REFLECT = [("xs, then m of the reverse of xs", lambda xs, m: xs + m(xs[::-1])),
           ("m of the reverse of xs", lambda xs, m: m(xs[::-1])),
           ("the reverse of xs, then m of xs", lambda xs, m: xs[::-1] + m(xs))]
PERIOD = [("xs, then m of xs", lambda xs, m: xs + m(xs)),
          ("xs, then m of xs, then m of m of xs", lambda xs, m: xs + m(xs) + m(m(xs)))]


# ------------------------------------------------------------------ rows in pairs
ACTIONS = [("reversed", OPFN["reverse"]), ("negated", OPFN["neg_all"])]


def commutes(term, act):
    """True when TERM of the input acted on is TERM of the input, or that acted on in turn
    (negated, for an integer), on 200 random inputs."""
    rng = random.Random("inputs for " + seqlib.term_str(term))
    xs = tuple(seqlib.rand_list(rng, 0, 8, 9) for _ in range(200))
    plain = seqlib.eval_term(term, {"xs": xs})
    moved = seqlib.eval_term(term, {"xs": tuple(act(x) for x in xs)})
    after = tuple(act(v) if isinstance(v, tuple) else -v for v in plain)
    return moved == plain or (act is OPFN["neg_all"] or isinstance(plain[0], tuple)) and moved == after


def pairs(names, each):
    """EACH functions for every action, each as a paired task and its control."""
    rng = random.Random("family paired")
    tasks, seen, group = [], set(), 0
    for action, act in ACTIONS:
        made = 0
        while made < each:
            term = seqlib.random_term(rng, 2 + made % 2, names, p_ys=0.0)
            if term is None or seqlib.term_str(term) in seen or not commutes(term, act):
                continue
            first = seqlib.make_inputs(rng, ["xs"], rows=4)["xs"]
            more = seqlib.make_inputs(rng, ["xs"], rows=4)["xs"]
            versions = {"paired": first + tuple(act(x) for x in first), "unpaired": first + more}
            if not all(sound_composition(term, {"xs": xs}) for xs in versions.values()):
                continue
            seen.add(seqlib.term_str(term))
            held_env = seqlib.make_inputs(rng, ["xs"], rows=HELD_OUT)
            for family, xs in versions.items():
                tasks.append(dict(
                    family=family, group=group, uses=seqlib.term_ops(term),
                    made_from="%s; rows 5 to 8 are %s" % (
                        seqlib.term_str(term),
                        "rows 1 to 4 " + action if family == "paired" else "drawn as rows 1 to 4"),
                    params=[("xs", L)], returns=seqlib.term_type(term),
                    rows=sequence_rows(term, {"xs": xs}),
                    held_out=sequence_rows(term, held_env)))
            group += 1
            made += 1
    return tasks


# ------------------------------------------------------------------ the file
def panel():
    names = names_in_scope()
    can_undo = undoable(names)
    cannot = [n for n in unary_maps(names) if n not in can_undo]
    hard = without_inverse_in(names, can_undo)
    families = [
        chains("peel", can_undo, names, 10),
        chains("blunt", cannot, names, 10),
        implicit(names, can_undo, hard, 8),
        laws(True),
        laws(False),
        folds(),
        branches(22),
        fold_sequences(),
        steps(20),
        recurrences(16),
        positional("reflect", REFLECT),
        positional("period", PERIOD),
        pairs(names, 12),
    ]
    tasks = []
    for family in families:
        groups = {}
        for position, task in enumerate(family):
            # a task that names no group is a group of its own
            key = task.get("group", ("alone", position))
            task["group"] = groups.setdefault(key, len(groups))
            task["held"] = task["group"] % 2 == 1
            tasks.append(task)
    return tasks, can_undo, hard


if __name__ == "__main__":
    directory = sys.argv[1]
    os.makedirs(directory, exist_ok=True)
    tasks, can_undo, hard = panel()
    with open(os.path.join(directory, "symmetry.sexp"), "w") as out:
        out.write(";;; The panel for symmetry and reorientation. Written by "
                  "gates/make-symmetry-tasks.py.\n")
        out.write(";;; :made-from is what the rows were computed from. "
                  "The kernel is not shown it.\n")
        for number, task in enumerate(tasks):
            write_task(out, number, task)
    print("functions that can be undone:", " ".join(can_undo))
    print("of those, with no inverse among the library's functions:", " ".join(hard))
    counts = {}
    for task in tasks:
        entry = counts.setdefault(task["family"], [0, 0])
        entry[0] += 1
        entry[1] += task["held"]
    print("%-18s %6s %9s" % ("family", "tasks", "held out"))
    for family, (total, held) in counts.items():
        print("%-18s %6d %9d" % (family, total, held))
    print("%-18s %6d %9d" % ("in all", len(tasks), sum(t["held"] for t in tasks)))
