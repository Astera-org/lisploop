"""A second family of questions about ordinary programs inside a library call."""
from argparse import ArgumentParser
from functools import reduce
from itertools import accumulate
from math import prod
from pathlib import Path
import random
import runpy

root = runpy.run_path(str(Path(__file__).with_name("response-data.py")))
c, output = root["c"], root["write_panel"]
INTEGER, BIT, ROW, MASK, PAIR = (root[k] for k in ("INTEGER", "BIT", "ROW", "MASK", "PAIR"))
SEED = 20261213743


def bodies():
    rows, points = c["seq"](ROW), c["seq"](PAIR)
    return [
        ((ROW,), "total", sum),
        ((ROW,), "debit", lambda xs: -sum(xs)),
        ((ROW,), "product", prod),
        ((ROW,), "reverse-debit", lambda xs: reduce(lambda a, x: x-a, xs, 0)),
        ((ROW,), "distance", lambda xs: sum(map(abs, xs))),
        ((ROW,), "energy", lambda xs: sum(x*x for x in xs)),
        ((ROW,), "high", lambda xs: max([0, *xs])),
        ((ROW,), "doubled", lambda xs: reduce(lambda a, x: 2*a+x, xs, 0)),
        ((MASK,), "ones", lambda m: sum(map(int, m))),
        ((MASK,), "zeros", lambda m: m.count(False)),
        ((MASK,), "balance", lambda m: m.count(True)-m.count(False)),
        ((MASK,), "prefix", lambda m: m.index(False) if False in m else len(m)),
        ((points,), "left-sum", lambda ps: sum(p[0] for p in ps)),
        ((points,), "dot", lambda ps: sum(x*y for x, y in ps)),
        ((rows,), "mass", lambda xss: sum(map(len, xss))),
        ((rows,), "longest", lambda xss: max([0, *map(len, xss)])),
        ((ROW, INTEGER), "balance", lambda xs, z: z-sum(xs)),
        ((ROW, BIT), "optional", lambda xs, b: sum(xs) if b else 0),
        ((MASK, INTEGER), "add-ones", lambda m, x: x+m.count(True)),
        ((ROW, ROW), "dot", lambda a, b: sum(x*y for x, y in zip(a, b))),
    ]


def cases():
    consumers = [("values", ROW, list), ("running", ROW, lambda v: list(accumulate(v))),
                 ("changes", ROW, lambda v: [b-a for a, b in zip(v, v[1:])]), ("sum", INTEGER, sum)]
    for types, name, fn in bodies():
        shown, _, test, longer = c["inputs"](types, SEED)
        group = "one" if len(types) == 1 else "two"
        for action, ordering in c["actions"]():
            if action not in {"same", "stride", "tail"}:
                continue
            label = f"{action}-{name}"
            for kind, result, consumer in consumers:
                sig = (":fn", tuple(map(c["seq"], types)), result)
                batches = [[(r, consumer([fn(*x) for x in zip(ordering(r[0]), *r[1:])])) for r in part]
                           for part in (shown, test, longer)]
                yield group, kind, label, sig, batches
                if kind == "values":
                    labels = [v for _, v in batches[0]]
                    random.Random(f"{SEED}/{group}/{label}").shuffle(labels)
                    corrupted = list(zip(shown, labels, strict=True))
                    assert corrupted != batches[0]
                    yield "shuffled", group, label, sig, [corrupted, *batches[1:]]


if __name__ == "__main__":
    cli = ArgumentParser(description=__doc__)
    cli.add_argument("out", type=Path)
    records = list(cases())
    assert len(records) == 300
    output(cli.parse_args().out, records, SEED)
