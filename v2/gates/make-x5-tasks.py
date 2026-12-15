"""Independent streams for X5, including tasks of true depth 5 and 6.

Only the offline generator sees compositions. Lisp gets task IDs, types
and rows. Neither the test files nor the composition index are loaded
by the learner. Use the same transfer files for different training orders.
"""

import argparse
import ast
import hashlib
from itertools import product
import json
from pathlib import Path
import random
import re
import runpy
import sys

sys.dont_write_bytecode = True
writer = runpy.run_path(str(Path(__file__).with_name("make-tasks.py")))
seq = writer["seqlib"]
SEED = 20261212
REPLICA = 20261213
N_GIVEN, N_ORACLE, N_TEST = 32, 64, 200


def depth(term):
    return 0 if isinstance(term, str) else 1 + max(map(depth, term[1:]))


def parse_expression(text):
    """Read an index recipe without executing any Python from the file."""
    def visit(node):
        if isinstance(node, ast.Name) and node.id in ("xs", "ys"):
            return node.id
        if (isinstance(node, ast.Call) and isinstance(node.func, ast.Name)
                and node.func.id in seq.OPSIG and not node.keywords):
            name = node.func.id
            args = tuple(map(visit, node.args))
            if tuple(map(seq.term_type, args)) == seq.OPSIG[name][0]:
                return (name, *args)
        raise ValueError(f"Invalid expression {text}")
    return visit(ast.parse(text, mode="eval").body)


def exchange(frame):
    return {"xs": frame["ys"], "ys": frame["xs"]}


def earlier_examples(previous):
    manifest = json.loads((previous / "x5" / "index.json").read_text())
    for key, entry in manifest.items():
        if not key.startswith("shift-"):
            yield key.split("-")[0], parse_expression(entry["expression"])
    exprs = re.findall(r':made-from "([^"]+)"', (previous / "battery.sexp").read_text())
    if len(exprs) != 1200:
        raise ValueError("Expected the original X4 battery")
    for e in exprs:
        yield "x4", parse_expression(e)
    for name, types, _, _ in seq.OPS:
        if all(t == seq.L for t in types):
            for args in product(("xs", "ys"), repeat=len(types)):
                yield "single", (name, *args)


def generate(rng, d, seen, probes, rename=False):
    # Choose syntax on a shared, disposable probe frame. Screening does
    # not condition the actual task rows or any validation/test sample.
    for _ in range(500000):
        term = seq.random_term(rng, d + rng.randrange(1 + d // 2), seq.OPNAMES)
        if not term or depth(term) != d or not seq.nondegenerate(term, probes):
            continue
        fingerprint = seq.eval_term(term, probes)
        other = seq.eval_term(term, exchange(probes)) if rename else None
        if fingerprint not in seen and other not in seen:
            seen.add(fingerprint)
            if rename:
                seen.add(other)
            return term
    raise ValueError(f"Could not supply another distinct term of depth {d}")


def rows(term, names, tag, count, shift):
    rng = random.Random(tag)
    env = seq.make_inputs(rng, names, rows=count, lo_len=0 if not shift else 7,
                          hi_len=8 if not shift else 14, vmax=9 if not shift else 23)
    return [(tuple(env[name][i] for name in names), y)
            for i, y in enumerate(seq.eval_term(term, env))]


def emit(out, term, key, training=False, shift=False, seed=SEED):
    leaves = sorted(set(seq.term_leaves(term)))
    ret = writer["lisp_type"](seq.term_type(term))
    params = " ".join(f"({name} (:seq :int))" for name in leaves)
    out.write(f"(:name {key} :params ({params}) :returns {ret}\n")
    samples = [(":rows", N_GIVEN)]
    if training:
        samples.append((":more-rows", N_ORACLE))
    samples.append((":judging" if training or key.startswith("validation-") else ":held-out", N_TEST))
    for field, count in samples:
        tag = f"{seed}/{key}/{field}"
        writer["write_rows"](out, field, rows(term, leaves, tag, count, shift))
    out.write(")\n")


def challenge(out, term, key, seed=SEED):
    """An extrapolation test for an archived formula, used only by the scorer."""
    names = sorted(set(seq.term_leaves(term)))
    out.write(f"(:name {key}\n")
    writer["write_rows"](out, ":held-out", rows(term, names, f"{seed}/challenge/{key}", N_TEST, True))
    out.write(")\n")


def catalog_challenges(out, seed=SEED):
    for key, (_, types, _, fn) in enumerate(seq.OPS):
        rng = random.Random(f"{seed}/challenge/{key}")
        inputs = [tuple(rng.randint(-23, 23) if t == seq.I else seq.rand_list(rng, 7, 14, 23)
                        for t in types) for _ in range(N_TEST)]
        out.write(f"(:name {key}\n")
        writer["write_rows"](out, ":held-out", [(args, fn(*args)) for args in inputs])
        out.write(")\n")


def make(folder, count, previous=None, curriculum=None, *, exclude=(), seed=None):
    if previous is not None and folder.exists():
        raise ValueError("The independent run needs a fresh output directory")
    folder.mkdir(parents=True, exist_ok=True)
    if seed is None:
        seed = 20261214 if curriculum else REPLICA if previous else SEED
    writer["library_tasks"](folder / "catalog.sexp", training_only=True)
    probes = seq.make_inputs(random.Random(SEED), ["xs", "ys"], rows=64, lo_len=0, hi_len=9)
    seen = set()
    if previous:
        # Keep the comparison frame fixed across both experiments,
        # even though the actual examples change. Reject aliases up
        # to an exchange of the two input coordinates in the replica.
        for _, prior in earlier_examples(previous):
            seen.update(seq.eval_term(prior, f) for f in (probes, exchange(probes)))
    for dataset in ([curriculum] if curriculum else []) + list(exclude):
        for key, row in json.loads((dataset / "index.json").read_text()).items():
            if not key.startswith("shift-"):
                term = parse_expression(row["expression"])
                seen.update(seq.eval_term(term, f) for f in (probes, exchange(probes)))
    # Reject aliases of a single primitive operation on this frame too.
    for name, types, _, _ in seq.OPS:
        if all(t == seq.L for t in types):
            for names in (("xs", "ys"), ("ys", "xs")):
                seen.add(seq.eval_term((name, *names[:len(types)]), probes))
    manifest = {}
    # Creating the final distribution first prevents a change in training
    # volume from implicitly moving the test set. The common fingerprint
    # index also excludes duplicate tasks across streams.
    with (folder / "retention.sexp").open("w") as test, (folder / "shift.sexp").open("w") as shifted:
        catalog_challenges(test, seed)
        for stream, n, levels in (("transfer", 240, [2, 3, 5, 6]), ("validation", 192, [2, 3, 4, 5]),
                                  ("stream", count, [2, 3, 4, 5, 6])):
            if curriculum:
                levels = [5, 6] if stream == "transfer" else [2, 3]
            rng = random.Random(f"{seed}/{stream}")
            with (folder / f"{stream}.sexp").open("w") as f:
                for i in range(n):
                    d = levels[i % len(levels)]
                    term = generate(rng, d, seen, probes, bool(previous))
                    key = f"{stream}-{i:05d}"
                    emit(f, term, key, training=stream == "stream", seed=seed)
                    manifest[key] = dict(depth=d, expression=seq.term_str(term), count=len(seq.term_ops(term)))
                    if stream == "transfer":
                        shifted_key = f"shift-{i:05d}"
                        emit(shifted, term, shifted_key, shift=True, seed=seed)
                        manifest[shifted_key] = manifest[key]
                    if stream == "stream":
                        challenge(test, term, key, seed)
    (folder / "index.json").write_text(json.dumps(manifest, sort_keys=True, indent=1) + "\n")
    with (folder / "SHA256SUMS").open("w") as f:
        for name in ("index.json", "catalog.sexp", "validation.sexp", "stream.sexp", "transfer.sexp", "shift.sexp",
                     "retention.sexp"):
            digest = hashlib.sha256((folder / name).read_bytes()).hexdigest()
            f.write(f"{digest}  {name}\n")
    print(f"{count} stream tasks, 192 validation, 240 unseen expressions, 240 shifted replications")


if __name__ == "__main__":
    cli = argparse.ArgumentParser()
    cli.add_argument("folder", type=Path)
    cli.add_argument("--count", type=int, default=2000)
    cli.add_argument("--independent-of", type=Path, metavar="TASKS",
                     help="Use a new seed and exclude the original X4 and X5 examples even after renaming")
    cli.add_argument("--curriculum", type=Path, metavar="REPLICA",
                     help="Also exclude the replica and keep depth five and six for testing only")
    cli.add_argument("--exclude", type=Path, action="append", default=[], metavar="DATA",
                     help="Exclude another X5 index without changing the depth distribution. Repeatable.")
    cli.add_argument("--seed", type=int, help="Seed for new compositions and their example sets")
    args = cli.parse_args()
    if args.curriculum and not args.independent_of:
        cli.error("Supply both --curriculum REPLICA and --independent-of TASKS")
    if args.exclude and not (args.independent_of and args.seed is not None):
        cli.error("Additional exclusions require --independent-of TASKS and a fresh --seed")
    make(args.folder, args.count, args.independent_of, args.curriculum, exclude=args.exclude, seed=args.seed)
