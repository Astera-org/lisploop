"""Specialize the typed X6 transfer grammar to ground tasks.

The generator sees no solved programs, laws, or policies. Selection on
PROBE is finished before examples or judging rows are generated. See
"Opening a learned equation on a ground task" in protocol.md.
"""
from argparse import ArgumentParser
from collections import Counter
from hashlib import sha256
import json
from operator import add, mul, sub
from pathlib import Path
from random import Random
import runpy

UNARY = {
    "inc": lambda x: x+1, "dec": lambda x: x-1, "neg": lambda x: -x,
    "double": lambda x: x+x, "square": lambda x: x*x, "reverse": lambda x: 1-x,
    "plus2": lambda x: x+2, "minus2": lambda x: x-2, "triple": lambda x: 3*x,
    "norm": abs, "positive": lambda x: max(0, x), "bit": lambda x: x % 2,
    "low": lambda x: min(x, 1), "complement": lambda x: -1-x,
    "mod3": lambda x: x % 3, "high": lambda x: max(1, x),
}
BINARY = {
    "+": add, "-": sub, "swap": lambda a, b: b-a, "*": mul,
    "min": min, "max": max, "twice": lambda a, b: a+b+b,
    "acc": lambda a, b: a+a-b,
}
POINTWISE = {"+": add, "-": sub, "*": mul}
PROBE = [(a, xs) for a in (-3, 0, 7) for xs in
         ((), (-1,), (4, -6), (2, 0, -3), (9, 6, -1, -2), (0, 4, 1, -7, -4, 3))]


def evaluate(tree, p, q, initial, xs):
    if tree == "i":
        return initial
    if tree == "xs":
        return xs
    node, *children = tree
    a = evaluate(children[0], p, q, initial, xs)
    if node in ("p", "q"):
        return tuple(map(p if node == "p" else q, a))
    if node == "point":
        return q(a)
    if node in ("left", "right", "reduce", "flipped"):
        s = initial
        trace = []
        for x in a:
            s = p(s, x) if node in ("left", "reduce") else p(x, s)
            trace.append(s)
        return s if node in ("reduce", "flipped") else tuple(trace)
    b = evaluate(children[1], p, q, initial, xs)
    if node == "pair":
        return p(a, b)
    fn = p if node == "zip" else POINTWISE[node]
    return tuple(fn(x, y) for x, y in zip(a, b, strict=True))


def signature(tree, p, q):
    return tuple(evaluate(tree, p, q, a, xs) for a, xs in PROBE)


def operators(tree):
    if isinstance(tree, str):
        return set()
    op, *args = tree
    return {op}.union(*(operators(a) for a in args))


def candidates(source, family, cost):
    mixed = family != "unary"
    seq, scalar = source["grammar"](mixed, cost)
    for tree in (scalar if family == "scalar" else seq)[cost]:
        inputs = source["used_inputs"](tree)
        if "xs" not in inputs:
            continue
        tokens = operators(tree)
        first = {"left", "right", "zip", "reduce", "flipped", "pair"} if mixed else {"p"}
        if not (tokens & {"q","point"} and tokens & first):
            continue
        for p in (BINARY if mixed else UNARY):
            for q in UNARY:
                yield tree, p, q, "i" in inputs


def population(source, n, seed, previous):
    rng = Random(seed)
    seen = {r["fingerprint"] for r in previous}
    selected = []
    for cost in (2, 3):
        for family in ("unary", "sequence", "scalar"):
            functions = UNARY if family == "unary" else BINARY
            pool = list(candidates(source, family, cost))
            rng.shuffle(pool)
            count = 0
            for tree, pname, qname, scalar in pool:
                p, q = functions[pname], UNARY[qname]
                values = signature(tree, p, q)
                key = sha256(repr(values).encode()).hexdigest()
                if key in seen or len(set(values)) < 3:
                    continue
                if (values == tuple(xs for a, xs in PROBE) or
                    values == tuple(a for a, xs in PROBE) or
                    values == signature(tree, p, lambda x: x) or
                    values == signature(tree, lambda x, *args: x, q)):
                    continue
                # Exclude a winning constant per length or initial
                # scalar by altering all sequence contents.
                if values == tuple(evaluate(tree, p, q, a, (0,)*len(xs)) for a, xs in PROBE):
                    continue
                seen.add(key)
                selected.append(dict(tree=tree, p=pname, q=qname, initial=scalar, family=family,
                                     cost=cost, fingerprint=key, postscan=tree[0]=="q" and
                                     tree[1][0] in ("left","right")))
                count += 1
                if count == n:
                    break
            assert count == n, (cost, family, count)
    rng.shuffle(selected)
    return [dict(id=i, **r) for i, r in enumerate(selected)]


def draw(rng, lengths, span, has_scalar, seen):
    rows = []
    for n in lengths:
        for attempt in range(1000):
            row = (rng.randint(-span, span) if has_scalar else 0,
                   tuple(rng.randint(-span, span) for _ in range(n)))
            if row not in seen:
                seen.add(row)
                rows.append(row)
                break
        else:
            raise ValueError(n)
    rng.shuffle(rows)
    return rows


def problem(source, item, rows):
    p = (UNARY if item["family"] == "unary" else BINARY)[item["p"]]
    q = UNARY[item["q"]]
    sexp = source["sexp"]
    params = ("(v0 :int) " if item["initial"] else "")+"(xs (:seq :int))"
    out = ":int" if item["family"] == "scalar" else "(:seq :int)"
    pairs = []
    for a, xs in rows:
        y = evaluate(item["tree"], p, q, a, xs)
        inputs = (str(a)+" " if item["initial"] else "")+sexp(xs)
        pairs.append(f"(({inputs}) {sexp(y)})")
    return f"(:name {item['id']} :params ({params}) :returns {out} :rows (\n"+"\n".join(pairs)+"))\n"


def main(args):
    source = runpy.run_path(str(args.kernel/"gates/make-x6-transfer.py"))
    old = [r for root in args.exclude for r in json.loads((root/"recipes.json").read_text())]
    recipes = population(source, args.n, args.seed, old)
    args.dest.mkdir(parents=True)
    (args.dest/"recipes.json").write_text(json.dumps(recipes, indent=2)+"\n")
    rng = Random(args.seed+1)
    with (args.dest/"given.sexp").open("x") as given, (args.dest/"judge.sexp").open("x") as judge:
        for item in recipes:
            # The empty sequence is unique without an initial scalar.
            seen = {(a if item["initial"] else 0, xs) for a, xs in PROBE if xs}
            def samples(lengths, span):
                return problem(source, item, draw(rng, lengths, span, item["initial"], seen))
            given.write(samples([2, 3, 3, 4, 4, 5, 5, 6], 7))
            judge.write(samples([0]+[1, 2, 3, 4, 6, 7, 8, 9]*8, 25))
    print("Strata", sorted(Counter((x["cost"],x["family"]) for x in recipes).items()))


if __name__ == "__main__":
    cli = ArgumentParser(description=__doc__)
    cli.add_argument("kernel", type=Path)
    cli.add_argument("dest", type=Path)
    cli.add_argument("seed", type=int)
    cli.add_argument("--n", type=int, required=True, help="Tasks per family and depth")
    cli.add_argument("--exclude", type=Path, nargs="*", default=[])
    main(cli.parse_args())
