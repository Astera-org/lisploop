"""Finite typed expression benchmark for transfer on unseen functions.

Reference evaluation and staging are independent of the Lisp grammar,
the dictionary it acquires and the laws it discovers. A disposable frame
decides sensitivity and aliases before any supervised samples are made.
"""

import argparse
from collections import Counter
from itertools import permutations, product
import json
from pathlib import Path
import random

SEED = 2026121326
THREE_SEED = 2026121363


def code(f):
    a, b, c, m, *cut = f
    args = "x y" if b else "x"
    t = f"(* {a} x)"
    if b:
        t = f"(+ {t} (* {b} y))"
    if cut:
        t = f"(if (< x {cut[0]}) {t} (- 0 {t}))"
    return f"(code ({args}) (- (mod (+ {t} {c}) {m}) {m // 2}))"


def design(rng, mixed, phase, three=False):
    mods, nf, ng, lengths = {
        "probe": ([31, 37, 41], 4, 4, (1, 2, 4, 6)),
        "train": ([11, 13, 17], 4, 3, (3, 5)),
        "score": ([7, 19, 23, 29], 5, 5, (0, 1, 2, 3, 4, 6, 8, 9)),
    }[phase]
    if three:
        nf, ng, lengths = {
            "probe": (3, 3, (1, 2, 4, 6)),
            "train": (2, 2, (2, 3, 5)),
            "score": (5, 2, (0, 1, 1, 2, 3, 4, 5, 6, 8, 9)),
        }[phase]
    seen = set()

    def column(n, binary=False):
        out = []
        while len(out) < n:
            m = rng.choice(mods)
            f = rng.randrange(1, m), rng.randrange(1, m) if binary else 0, rng.randrange(m), m
            if three and phase == "score":
                f += (rng.randint(-4, 4),)
            if f not in seen:
                seen.add(f)
                out.append(f)
        return out
    p = column(nf, mixed)
    q = p if three and phase == "probe" and not mixed else column(ng)
    tail = [q if phase == "probe" else column(ng)] if three else []
    span = 21 if phase == "score" else 9
    arrays = [(rng.randint(-5, 5), tuple(rng.randint(-span, span) for _ in range(n))) for n in lengths]
    rows = list(product(p, q, *tail, arrays))
    rng.shuffle(rows)
    return rows


def grammar(mixed, n, three=False):
    seq = [["xs"]]
    scalar = [["i"]]
    for k in range(1, n + 1):
        unary = ("q", "left", "right") if mixed else ("p", "q")
        if three:
            unary += ("r",)
        binary = ("zip",) if mixed else ("+", "-", "*")
        block = [(op, a) for op in unary for a in seq[k-1]]
        block.extend((op, a, b) for op in binary for j in range(k)
                     for a in seq[j] for b in seq[k-1-j])
        seq.append(block)
        if mixed:
            z = [(op, a) for op in ("reduce", "flipped") for a in seq[k-1]]
            z.extend(("point", a) for a in scalar[k-1])
            if three:
                z.extend(("third", a) for a in scalar[k-1])
            z.extend(("pair", a, b) for j in range(k) for a in scalar[j] for b in scalar[k-1-j])
            scalar.append(z)
    return seq, scalar


def ref(term, row):
    p, q, *tail, (initial, xs) = row

    def apply(f, u, v=0):
        a, b, c, m, *cut = f
        t = a*u + b*v
        return ((-t if cut and u >= cut[0] else t) + c) % m - m//2
    if term == "xs":
        return xs
    if term == "i":
        return initial
    op, *parts = term
    x = ref(parts[0], row)
    if op in ("p", "q", "r"):
        f = p if op == "p" else q if op == "q" else tail[0]
        return tuple(apply(f, t) for t in x)
    if op in ("left", "right", "reduce", "flipped"):
        acc = initial
        result = []
        for t in x:
            acc = apply(p, acc, t) if op in ("left", "reduce") else apply(p, t, acc)
            result.append(acc)
        return acc if op in ("reduce", "flipped") else tuple(result)
    if op == "point":
        return apply(q, x)
    if op == "third":
        return apply(tail[0], x)
    y = ref(parts[1], row)
    if op == "pair":
        return apply(p, x, y)
    if op == "zip":
        return tuple(apply(p, u, v) for u, v in zip(x, y, strict=True))
    if op == "+":
        return tuple(u + v for u, v in zip(x, y, strict=True))
    if op == "-":
        return tuple(u - v for u, v in zip(x, y, strict=True))
    if op == "*":
        return tuple(u * v for u, v in zip(x, y, strict=True))
    raise ValueError(term)


def depends(rows, values, column):
    by = {}
    for row, value in zip(rows, values, strict=True):
        key = row[:column] + row[column+1:]
        if by.setdefault(key, value) != value:
            return True
    return False


def sexp(value):
    return str(value) if isinstance(value, int) else "(" + " ".join(map(str, value)) + ")"


def used_inputs(tree):
    if isinstance(tree, str):
        return {tree}
    node, *children = tree
    return ({"i"} if node in ("left", "right", "reduce", "flipped") else set()).union(
        *(used_inputs(t) for t in children))


def problem(n, mixed, scalar, tree, rows):
    ptype = "(:fn (:int :int) :int)" if mixed else "(:fn (:int) :int)"
    inputs = used_inputs(tree)
    params = f"(p {ptype}) (q (:fn (:int) :int))"
    if len(rows[0]) == 4:
        params += " (r (:fn (:int) :int))"
    if "i" in inputs:
        params += " (i :int)"
    if "xs" in inputs:
        params += " (xs (:seq :int))"
    result = ":int" if scalar else "(:seq :int)"
    samples = []
    for row in rows:
        *functions, (i, xs) = row
        args = " ".join(map(code, functions))
        if "i" in inputs:
            args += " " + sexp(i)
        if "xs" in inputs:
            args += " " + sexp(xs)
        samples.append(f"(({args}) {sexp(ref(tree, row))})")
    return f"(:name {n} :params ({params}) :returns {result} :rows (\n" + "\n".join(samples) + "))\n"


def permutations_of_rows(probe, mixed):
    index = {r: i for i, r in enumerate(probe)}
    assert len(index) == len(probe)
    for order in permutations(range(3)):
        if not mixed or order[0] == 0:
            yield [index[tuple(r[j] for j in order) + r[3:]] for r in probe]


def generate(dest, three=False):
    dest.mkdir(parents=True, exist_ok=True)
    rng = random.Random(THREE_SEED if three else SEED)
    index = []
    with (dest / "train.sexp").open("w") as given, (dest / "score.sexp").open("w") as held:
        for mixed in (False, True):
            seen = set()
            probe = design(rng, mixed, "probe", three)
            orders = list(permutations_of_rows(probe, mixed)) if three else []
            for scalar, levels in enumerate(grammar(mixed, 5 if three else 4, three)):
                for cost, terms in enumerate(levels):
                    if three and cost < 3:
                        continue
                    if three:
                        rng.shuffle(terms)
                    pool = []
                    for tree in terms:
                        signature = tuple(ref(tree, row) for row in probe)
                        key = (min(tuple(signature[i] for i in ix) for ix in orders)
                               if three else signature)
                        if key in seen:
                            continue
                        seen.add(key)
                        if all(depends(probe, signature, col) for col in range(3 if three else 2)):
                            pool.append(tree)
                            if three and len(pool) == 32:
                                break
                    for tree in pool if three else rng.sample(pool, min(32, len(pool))):
                        n = len(index)
                        family = "unary" if not mixed else "scalar" if scalar else "sequence"
                        exact = len(pool) if not three or len(pool) < 32 else None
                        index.append(dict(id=n, family=family, operations=cost, tree=tree, eligible=exact))
                        train = design(rng, mixed, "train", three)
                        test = design(rng, mixed, "score", three)
                        assert (len(train), len(test)) == (24, 200)
                        for col in range(3 if three else 2):
                            assert not ({r[col] for r in train} & {r[col] for r in test})
                        given.write(problem(n, mixed, scalar, tree, train))
                        held.write(problem(n, mixed, scalar, tree, test))
    (dest / "recipes.json").write_text(json.dumps(index, indent=2) + "\n")
    print("Tasks per stratum", sorted(Counter((e["family"], e["operations"]) for e in index).items()))


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("folder", type=Path)
    cli.add_argument("--three", action="store_true", help="Require three supplied functions")
    opts = cli.parse_args()
    generate(opts.folder, opts.three)
