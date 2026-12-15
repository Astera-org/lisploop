"""New expression and function workloads for relations on intermediate calls."""
import argparse
from collections import Counter
from hashlib import sha256
from itertools import accumulate
import json
from pathlib import Path
import random
import runpy

HERE = Path(__file__).resolve().parent
o = runpy.run_path(str(HERE / "orders-data.py"))
c, ov, gen, seq = (o[k] for k in ("c", "ov", "gen", "seq"))
INTEGER, BIT, ROW, MASK, PAIR, show = (o[k] for k in ("INTEGER", "BIT", "ROW", "MASK", "PAIR", "show"))
SEED = 20261213691
FLAG = ":tuple", BIT, INTEGER
NESTED = ":tuple", INTEGER, ROW


def expressions(args):
    frame = seq.make_inputs(random.Random(20261212), ["xs", "ys"], rows=64, lo_len=0, hi_len=9)
    frames = frame, gen["exchange"](frame)
    seen = set()
    for _, recipe in gen["earlier_examples"](args.tasks):
        seen.update(ov["fingerprints"](recipe, frames))
    for folder in (args.replica, args.graded):
        for recipe in ov["index"](folder).values():
            seen.update(ov["fingerprints"](recipe, frames))
    old = json.loads(args.orders.with_suffix(".json").read_text())
    for row in old:
        if row["group"] == "integer":
            seen.update(ov["fingerprints"](gen["parse_expression"](row["recipe"]), frames))
    rng = random.Random(f"{SEED}/expressions")
    for k in range(96):
        depth = 3 + k % 3
        term = gen["generate"](rng, depth, seen, frame, True)
        names = sorted(set(seq.term_leaves(term)))
        sig = (":fn", (ROW,) * len(names), ROW if seq.term_type(term) == seq.L else INTEGER)
        batches, keys = [], set()
        for name, size, wide in (("given", 16, False), ("ordinary", 48, False), ("long", 48, True)):
            out = []
            for row in gen["rows"](term, names, f"{SEED}/{name}/{k}", 4*size, wide):
                key = show(row[0])
                if key not in keys:
                    keys.add(key)
                    out.append(row)
                    if len(out) == size:
                        break
            assert len(out) == size
            batches.append(out)
        yield "integer", depth, seq.term_str(term), sig, batches


def functions():
    return [
        ((PAIR,), "weighted", lambda p: p[0] + 2*p[1]),
        ((PAIR,), "absolute-gap", lambda p: abs(p[1] - p[0])),
        ((FLAG,), "positive-shift", lambda p: p[1] + 1 if p[0] else p[1]),
        ((FLAG,), "clip", lambda p: 0 if p[0] else p[1]),
        ((NESTED,), "slope", lambda p: p[0] - len(p[1])),
        ((ROW,), "inside", lambda r: max(0, len(r) - 2)),
        ((MASK,), "parity", lambda m: len(m) % 2),
        (((":tuple", ROW, MASK),), "compare", lambda p: len(p[0]) - len(p[1])),
        ((INTEGER, INTEGER), "product-gap", lambda a, b: (b - a)*a),
        ((INTEGER, INTEGER), "absolute-gap", lambda a, b: abs(a-b)),
        ((PAIR, INTEGER), "combine", lambda p, v: p[0] + p[1] - v),
        ((BIT, INTEGER), "sign", lambda b, a: a if b else -a),
        ((BIT, FLAG), "agree", lambda b, p: p[1] if b == p[0] else 0),
        ((ROW, INTEGER), "shift", lambda r, a: len(r) + a),
        ((ROW, MASK), "compare", lambda a, b: len(a) - len(b)),
        ((MASK, BIT), "direction", lambda m, b: len(m) if b else -len(m)),
    ]


def reductions():
    return [("sum", INTEGER, sum),
            ("running", ROW, lambda v: list(accumulate(v))),
            ("changes", ROW, lambda v: [b-a for a, b in zip(v, v[1:])]),
            ("alternating", INTEGER, lambda v: sum(v[::2]) - sum(v[1::2])),
            ("span", INTEGER, lambda v: max([0, *v]) - min([0, *v]))]


def projected():
    for types, name, f in functions():
        given, _, ordinary, longer = c["inputs"](types, SEED)
        arity = "one" if len(types) == 1 else "two"
        for action, transform in c["actions"]():
            if action not in ("same", "tail", "stride"):
                continue

            def values(row):
                return [f(*args) for args in zip(transform(row[0]), *row[1:])]

            for kind, result, reduce in reductions():
                sig = (":fn", tuple(map(c["seq"], types)), result)
                batches = [[(row, reduce(values(row))) for row in batch] for batch in (given, ordinary, longer)]
                label = action + "-" + name
                yield arity, kind, label, sig, batches
                if kind == "sum":
                    labels = [answer for _, answer in batches[0]]
                    random.Random(f"{SEED}/{arity}/{label}").shuffle(labels)
                    corrupted = list(zip(given, labels, strict=True))
                    assert corrupted != batches[0]
                    yield "shuffled", arity, label, sig, [corrupted, *batches[1:]]


def write_panel(stem, records, seed):
    random.Random(seed).shuffle(records)
    forms, data, seen = [], [], set()
    for k, (group, kind, name, sig, samples) in enumerate(records):
        assert list(map(len, samples)) == [16, 48, 48]
        assert len({show(row) for sample in samples for row, _ in sample}) == 112
        token = show((sig, samples))
        assert token not in seen
        seen.add(token)
        data.append(dict(group=group, kind=kind, recipe=name, id=k, signature=show(sig), returns=show(sig[-1])))
        params = [(f"x{i}", tp) for i, tp in enumerate(sig[1])]
        forms.append(show([":name", k, ":params", params, ":returns", sig[-1],
                           ":rows", samples[0], ":checks", samples[1] + samples[2]]))
    print(Counter(r["group"] for r in data))
    for ext, text in ((".json", json.dumps(data, indent=1)), (".sexp", "\n".join(forms))):
        path = stem.with_suffix(ext)
        path.write_text(text + "\n")
        print(sha256(path.read_bytes()).hexdigest(), ext)


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    for field in ("replica", "graded", "orders", "out"):
        cli.add_argument(field, type=Path)
    cli.add_argument("--tasks", type=Path, default=HERE.parents[1] / "v2/gates/results/tasks")
    args = cli.parse_args()
    records = [*expressions(args), *projected()]
    assert len(records) == 384
    write_panel(args.out, records, SEED)
