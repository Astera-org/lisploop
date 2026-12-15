"""Fresh data, shape actions, contexts and cross-products for composition.

No solver, learner, discovery archive or results from the first trial.
"""
from pathlib import Path
import argparse
import random
import runpy

g = runpy.run_path(str(Path(__file__).with_name("scheme-data.py")))
INTEGER, BIT, ROW, MASK, PAIR = (g[k] for k in ("INTEGER", "BIT", "ROW", "MASK", "PAIR"))
seq, show = g["seq"], g["show"]
FLAGS = ":tuple", BIT, INTEGER
ROWS = seq(ROW)
POINTS = seq(PAIR)


def actions():
    # Identity and reversal are controls. The others stress selection,
    # rotation, repetition, endpoints and the response to short inputs.
    return [
        ("same", lambda a: a),
        ("reverse", lambda a: a[::-1]),
        ("tail", lambda a: a[1:]),
        ("init", lambda a: a[:-1]),
        ("stride", lambda a: a[::2]),
        ("second", lambda a: a[1::2]),
        ("left", lambda a: a[1:] + a[:1]),
        ("right", lambda a: a[-1:] + a[:-1]),
        ("mirror", lambda a: a + a[::-1]),
        ("twice", lambda a: [x for y in a for x in (y, y)]),
        ("interior", lambda a: a[1:-1]),
        ("firsttwo", lambda a: a[:2]),
    ]


def unary():
    return [
        (INTEGER, INTEGER, "magnitude", abs),
        (INTEGER, BIT, "higher", lambda x: 1 < x),
        (BIT, PAIR, "bits", lambda x: (int(x), int(not x))),
        (PAIR, INTEGER, "total", sum),
        (PAIR, BIT, "opposite", lambda p: (p[0] < 0) != (p[1] < 0)),
        (ROW, ROW, "grow", lambda r: r + r[:1]),
        (ROW, ROW, "inside", lambda r: r[1:]),
        (MASK, BIT, "long", lambda r: 1 < len(r)),
        (MASK, MASK, "turn", lambda r: r[::-1]),
        (FLAGS, INTEGER, "set", lambda p: p[1] if p[0] else 0),
        (FLAGS, BIT, "flag", lambda p: p[0]),
        (ROWS, ROW, "top", lambda s: s[0] if s else []),
        (POINTS, INTEGER, "length", len),
        (POINTS, POINTS, "less", lambda s: s[:-1]),
    ]


def binary():
    return [
        (INTEGER, INTEGER, INTEGER, "delta", lambda x, y: y-x),
        (BIT, BIT, BIT, "implies", lambda x, y: not x or y),
        (ROW, ROW, ROW, "concatenate", lambda a, b: a+b),
        (ROW, INTEGER, INTEGER, "subtract", lambda r, x: len(r)-x),
        (PAIR, INTEGER, INTEGER, "add", lambda p, x: p[1]+x),
        (FLAGS, ROW, BIT, "bound", lambda p, r: p[1] < len(r)),
    ]


def compose():
    for name, h in actions():
        for a, result, tag, f in unary():
            yield name, (a,), result, "one-" + tag, lambda x, h=h, f=f: list(map(f, h(x)))
        for a, b, result, tag, f in binary():
            yield name, (a, b), result, "first-" + tag, lambda x, y, h=h, f=f: list(map(f, h(x), y))
            # Truncation to two before zipping gives identical pairs on either side.
            if name not in ("same", "firsttwo"):
                yield name, (a, b), result, "second-" + tag, lambda x, y, h=h, f=f: list(map(f, x, h(y)))
    # A correct forward assignment of values is insufficient in these cases.
    for a in (INTEGER, BIT, PAIR, FLAGS, ROW, MASK, ROWS, POINTS):
        yield "other", (a,), INTEGER, "rank", lambda x: list(range(len(x)))[::-1]
        yield "other", (a,), BIT, "ends", lambda x: [i in (0, len(x)-1) for i in range(len(x))]
        yield "other", (a,), a, "scatter", lambda x: x[1::2] + x[::2]
        yield "other", (a,), a, "odd-size", lambda x: x if len(x) % 2 else x[::-1]


def inputs(args, seed):
    rng = random.Random(f"{seed} {show(args)}")
    seen = set()

    def item(kind, wide, depth=0):
        if kind == INTEGER:
            return rng.randint(-21, 21) if wide else rng.randint(-8, 8)
        if kind == BIT:
            return bool(rng.randrange(2))
        if kind[0] == ":tuple":
            return tuple(item(t, wide, depth+1) for t in kind[1:])
        assert kind[0] == ":seq"
        cap = 4 if depth else (9 if wide else 5)
        return [item(kind[1], wide, depth+1) for _ in range(rng.randint(0, cap))]

    def batch(count, wide):
        out = []
        while len(out) < count:
            lengths = [rng.randint(11 if wide else 0, 18 if wide else 10) if seen else 0 for _ in args]
            row = [[item(a, wide) for _ in range(n)] for a, n in zip(args, lengths)]
            key = show(row)
            if key not in seen:
                out.append(row)
                seen.add(key)
        return out

    return [batch(n, wide) for n, wide in ((16, False), (32, False), (48, False), (48, True))]


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("base", type=Path)
    p.add_argument("--seed", type=int, default=20261213072)
    a = p.parse_args()
    g["main"](a.base, a.seed, compose, inputs)
