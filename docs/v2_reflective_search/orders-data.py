"""New inputs for acquired choices. The two sources share the same split and names."""

import argparse
from collections import Counter
from hashlib import sha256
from itertools import accumulate
import json
from pathlib import Path
import random
import runpy

ROOT = Path(__file__).resolve().parent
c = runpy.run_path(str(ROOT / "composition-data.py"))
ov = runpy.run_path(str(ROOT / "overlap.py"))
gen, seq = ov["gen"], ov["seq"]
INTEGER, BIT, ROW, MASK, PAIR, show = (c[k] for k in ("INTEGER", "BIT", "ROW", "MASK", "PAIR", "show"))
SEED = 202612139


def integer_cases(tasks, replica, graded):
    frame = seq.make_inputs(random.Random(20261212), ["xs", "ys"], rows=64, lo_len=0, hi_len=9)
    frames = frame, gen["exchange"](frame)
    seen = set()
    for _, recipe in gen["earlier_examples"](tasks):
        seen.update(ov["fingerprints"](recipe, frames))
    for folder in (replica, graded):
        for recipe in ov["index"](folder).values():
            seen.update(ov["fingerprints"](recipe, frames))
    rng = random.Random(f"{SEED}/orders")
    for i in range(192):
        depth = 2 + i % 3
        t = gen["generate"](rng, depth, seen, frame, True)
        names = sorted(set(seq.term_leaves(t)))
        batches = [gen["rows"](t, names, f"{SEED}/orders/{i}/{field}", n, wide)
                   for field, n, wide in (("given", 16, False), ("ordinary", 48, False), ("longer", 48, True))]
        sig = (":fn", (ROW,) * len(names), ROW if seq.term_type(t) == seq.L else INTEGER)
        yield dict(group="integer", kind=depth, recipe=seq.term_str(t)), sig, batches


def projections():
    flag = ":tuple", INTEGER, BIT
    nested = ":tuple", INTEGER, ROW
    rows = ":seq", MASK
    return [(PAIR, "difference", lambda p: p[0]-p[1]),
            (ROW, "distance", lambda r: len(r)-1),
            (MASK, "take", lambda m: int(bool(m) and m[0])),
            (flag, "signed", lambda p: p[0] if p[1] else -p[0]),
            (nested, "extra", lambda p: p[0] + len(p[1])),
            (rows, "offset", lambda m: 1 + len(m)),
            ((":seq", PAIR), "negative", lambda r: -len(r)),
            ((":tuple", BIT, BIT), "xor", lambda p: int(p[0] != p[1]))]


def variants():
    for tp, name, f in projections():
        given, _, ordinary, longer = c["inputs"]((tp,), SEED)
        for order, h in c["actions"]():
            if order not in ("same", "tail", "init", "interior", "stride", "second"):
                continue
            for kind, reducer in (("values", list), ("sum", sum), ("running", lambda a: list(accumulate(a))),
                                  ("changes", lambda a: [b-u for u, b in zip(a, a[1:])])):
                sig = (":fn", (c["seq"](tp),), INTEGER if kind == "sum" else ROW)
                samples = [[(r, reducer([f(x) for x in h(r[0])])) for r in part]
                           for part in (given, ordinary, longer)]
                yield dict(group="projection", kind=kind, recipe=order + "-" + name), sig, samples


def main(args):
    data = [*integer_cases(args.tasks, args.replica, args.graded), *variants()]
    assert len(data) == 384
    random.Random(SEED).shuffle(data)
    manifest, forms, outputs = [], [], set()
    for index, (meta, sig, batches) in enumerate(data):
        params = [(f"x{k}", t) for k, t in enumerate(sig[1])]
        meta.update(id=index, signature=show(sig), returns=show(sig[-1]))
        key = show((sig, batches))
        assert key not in outputs
        outputs.add(key)
        manifest.append(meta)
        forms.append(show([":name", index, ":params", params, ":returns", sig[-1],
                           ":rows", batches[0], ":checks", batches[1] + batches[2]]))
    print(Counter((r["group"], r["returns"]) for r in manifest))
    for ext, text in ((".json", json.dumps(manifest, indent=1)), (".sexp", "\n".join(forms))):
        file = args.out.with_suffix(ext)
        file.write_text(text + "\n")
        print(sha256(file.read_bytes()).hexdigest(), ext)


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    for name in ("replica", "graded", "out"):
        p.add_argument(name, type=Path)
    p.add_argument("--tasks", type=Path, default=ROOT.parents[1] / "v2/gates/results/tasks")
    main(p.parse_args())
