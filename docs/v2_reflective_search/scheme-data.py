"""Typed transfer problems. No kernel, learned definitions or example solutions as input."""

import argparse
from collections import Counter
from itertools import accumulate
import hashlib
import json
from pathlib import Path
import random

INTEGER, BIT = ":int", ":bool"
PAIR = (":tuple", INTEGER, INTEGER)


def seq(element):
    return ":seq", element


ROW = seq(INTEGER)
MASK = seq(BIT)


def scalar(x):
    return (x[0] if x else 0)


def unary():
    # Some output types coincide with the element type. For others
    # successful reuse requires a change in the type of the result.
    return [
        (INTEGER, BIT, "negative", lambda x: x < 0),
        (INTEGER, BIT, "even", lambda x: x % 2 == 0),
        (INTEGER, BIT, "unit", lambda x: abs(x) == 1),
        (INTEGER, PAIR, "plus", lambda x: (x, x + 1)),
        (INTEGER, PAIR, "split", lambda x: (x // 2, x % 2)),
        (INTEGER, ROW, "wrap", lambda x: [x]),
        (INTEGER, ROW, "copy", lambda x: [x] * (x % 3)),
        (BIT, INTEGER, "sign", lambda x: 1 if x else -1),
        (BIT, BIT, "complement", lambda x: not x),
        (BIT, ROW, "emit", lambda x: [1] if x else []),
        (PAIR, INTEGER, "diff", lambda p: p[0] - p[1]),
        (PAIR, INTEGER, "max", max),
        (PAIR, BIT, "less", lambda p: p[0] < p[1]),
        (PAIR, BIT, "parity", lambda p: (p[0] - p[1]) % 2 == 0),
        (PAIR, PAIR, "flip", lambda p: (p[1], p[0])),
        (PAIR, PAIR, "sort", lambda p: tuple(sorted(p))),
        (PAIR, PAIR, "delta", lambda p: (p[0], p[1] - p[0])),
        (ROW, INTEGER, "width", len),
        (ROW, INTEGER, "sum", sum),
        (ROW, INTEGER, "first", scalar),
        (ROW, INTEGER, "last", lambda r: scalar(r[::-1])),
        (ROW, INTEGER, "countneg", lambda r: sum(x < 0 for x in r)),
        (ROW, BIT, "blank", lambda r: not r),
        (ROW, BIT, "evenwidth", lambda r: len(r) % 2 == 0),
        (ROW, BIT, "hasneg", lambda r: any(x < 0 for x in r)),
        (ROW, BIT, "front", lambda r: scalar(r) < 0),
        (ROW, ROW, "back", lambda r: r[::-1]),
        (ROW, ROW, "init", lambda r: r[:-1]),
        (ROW, ROW, "tail", lambda r: r[1:]),
        (ROW, ROW, "prefix", lambda r: r[:2]),
        (ROW, ROW, "alternate", lambda r: r[::2]),
        (ROW, ROW, "rotate", lambda r: r[1:] + r[:1]),
        (ROW, ROW, "square", lambda r: [x*x for x in r]),
        (ROW, ROW, "nonneg", lambda r: [x for x in r if x >= 0]),
        (ROW, MASK, "neg", lambda r: [x < 0 for x in r]),
        (ROW, PAIR, "ends", lambda r: (scalar(r), scalar(r[::-1]))),
        (MASK, INTEGER, "votes", sum),
        (MASK, BIT, "some", any),
        (MASK, ROW, "positions", lambda r: [i for i, x in enumerate(r) if x]),
        (MASK, MASK, "end", lambda r: r[-2:]),
    ]


def paired():
    return [
        (INTEGER, BIT, "decrease", lambda x, y: y < x),
        (INTEGER, PAIR, "edge", lambda x, y: (x, y)),
        (BIT, BIT, "change", lambda x, y: x != y),
        (BIT, BIT, "rising", lambda x, y: y and not x),
        (PAIR, INTEGER, "cross", lambda x, y: x[0] + y[1]),
        (PAIR, PAIR, "link", lambda x, y: (x[1], y[0])),
        (PAIR, BIT, "over", lambda x, y: x[1] < y[0]),
        (ROW, ROW, "longer", lambda x, y: x if len(y) < len(x) else y),
        (ROW, ROW, "truncate", lambda x, y: x[:len(y)]),
        (ROW, PAIR, "sizes", lambda x, y: (len(x), len(y))),
        (ROW, INTEGER, "imbalance", lambda x, y: len(y) - len(x)),
        (ROW, BIT, "wider", lambda x, y: len(x) < len(y)),
        (ROW, BIT, "signchange", lambda x, y: (scalar(x) < 0) != (scalar(y) < 0)),
        (MASK, MASK, "fallback", lambda x, y: x or y),
        (MASK, BIT, "matches", lambda x, y: any(x) == any(y)),
    ]


def mixed():
    return [
        (BIT, INTEGER, INTEGER, "gate", lambda x, y: y if x else 0),
        (BIT, ROW, ROW, "choose", lambda x, y: y if x else []),
        (ROW, INTEGER, BIT, "exceeds", lambda x, y: y < len(x)),
        (ROW, INTEGER, INTEGER, "take", lambda x, y: x[y] if 0 <= y < len(x) else 0),
        (ROW, INTEGER, ROW, "prefixrow", lambda x, y: x[:max(0, y)]),
        (PAIR, BIT, INTEGER, "lookup", lambda x, y: x[0] if y else x[1]),
        (PAIR, INTEGER, BIT, "inside", lambda x, y: x[0] <= y < x[1]),
        (MASK, ROW, ROW, "compress", lambda x, y: [b for a, b in zip(x, y) if a]),
        (ROW, MASK, INTEGER, "shared", lambda x, y: min(len(x), len(y))),
        (BIT, PAIR, PAIR, "exchange", lambda x, y: y if x else y[::-1]),
    ]


def context():
    # Controls for which transforming a single cell in isolation is insufficient.
    return [
        (INTEGER, BIT, "above", lambda xs: [x > len(xs) for x in xs]),
        (INTEGER, INTEGER, "sumto", lambda xs: list(accumulate(xs))),
        (BIT, INTEGER, "sofar", lambda xs: list(accumulate(map(int, xs)))),
        (BIT, BIT, "past", lambda xs: list(accumulate(xs, lambda a, b: a or b))),
        (BIT, BIT, "neighbors", lambda xs: [x != y for x, y in zip(xs, xs[2:])]),
        (PAIR, PAIR, "reversed", lambda xs: xs[::-1]),
        (PAIR, INTEGER, "moving", lambda xs: [x[i % 2] for i, x in enumerate(xs)]),
        (PAIR, BIT, "next", lambda xs: [x[0] < xs[(i+1) % len(xs)][0] for i, x in enumerate(xs)]),
        (ROW, ROW, "even", lambda xs: xs[::2]),
        (ROW, ROW, "both", lambda xs: [x[1:] for x in xs[1:]]),
        (ROW, INTEGER, "diag", lambda xs: [x[i] if i < len(x) else 0 for i, x in enumerate(xs)]),
        (ROW, INTEGER, "flat", lambda xs: [x for r in xs for x in r]),
        (ROW, INTEGER, "running", lambda xs: list(accumulate(map(len, xs)))),
        (ROW, BIT, "wide", lambda xs: [len(xs) < len(r) for r in xs]),
        (ROW, ROW, "transpose", lambda xs: list(map(list, zip(*xs)))),
        (MASK, ROW, "indices", lambda xs: [[i+j for i, y in enumerate(x) if y] for j, x in enumerate(xs)]),
    ]


def recipes():
    for a, res, name, f in unary():
        yield "single", (a,), res, name, lambda xs, f=f: list(map(f, xs))
        if res == BIT:
            yield "filter", (a,), a, name, lambda xs, f=f: list(filter(f, xs))
        if a in (PAIR, ROW, MASK):
            yield "outer", (a,), res, name, lambda xs, f=f: list(map(f, xs[::-1]))
    for a, res, name, f in paired():
        yield "adjacent", (a,), res, name, lambda xs, f=f: list(map(f, xs, xs[1:]))
        yield "aligned", (a, a), res, name, lambda xs, ys, f=f: list(map(f, xs, ys))
    for a, b, res, name, f in mixed():
        yield "mixed", (a, b), res, name, lambda xs, ys, f=f: list(map(f, xs, ys))
    for a, res, name, f in context():
        yield "context", (a,), res, name, f

def show(x):
    if isinstance(x, (list, tuple)):
        return "(" + " ".join(map(show, x)) + ")"
    if isinstance(x, bool):
        return "t" if x else "nil"
    return str(x)


def generate(args, seed):
    rng = random.Random(f"{seed} {show(args)}")
    seen = set()

    def item(kind, long):
        if kind == INTEGER:
            return rng.randint(-19, 19) if long else rng.randint(-6, 6)
        if kind == BIT:
            return bool(rng.randrange(2))
        if kind == PAIR:
            return item(INTEGER, long), item(INTEGER, long)
        assert kind in (ROW, MASK)
        return [item(kind[1], long) for _ in range(rng.randint(0, 11 if long else 6))]

    def batch(n, long):
        out = []
        while len(out) < n:
            if not seen:
                row = [[] for _ in args]
            else:
                row = [[item(a, long) for _ in range(rng.randint(10 if long else 0, 20 if long else 9))]
                       for a in args]
            key = show(row)
            if key not in seen:
                out.append(row)
                seen.add(key)
        return out

    return [batch(n, long) for n, long in ((16, False), (32, False), (48, False), (48, True))]


def main(base, seed, tasks=recipes, draw=generate):
    meta = []
    inputs = {}
    rows = []
    outputs = set()
    for i, (group, args, res, name, f) in enumerate(tasks()):
        if args not in inputs:
            inputs[args] = draw(args, seed)
        sig = (":fn", tuple(map(seq, args)), seq(res))
        samples = []
        for key, batch in zip((":given", ":query", ":ordinary", ":longer"), inputs[args]):
            samples += [key, [(row, f(*row)) for row in batch]]
        result = (show(sig), show(samples))
        assert result not in outputs, (group, name, sig)
        outputs.add(result)
        rows.append(show([i, sig] + samples))
        meta.append(dict(id=i, group=group, name=name, input=show(args), output=show(res)))
    base.with_suffix(".sexp").write_text("\n".join(rows) + "\n")
    base.with_suffix(".json").write_text(json.dumps(meta, indent=2) + "\n")
    print(f"{len(meta)} problems", Counter(m["group"] for m in meta))
    for ext in (".json", ".sexp"):
        print(hashlib.sha256(base.with_suffix(ext).read_bytes()).hexdigest(), ext)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("base", type=Path)
    parser.add_argument("--seed", type=int, default=20261213071)
    cli = parser.parse_args()
    main(cli.base, cli.seed)

