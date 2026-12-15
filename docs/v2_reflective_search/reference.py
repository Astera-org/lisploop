"""Compile scored recipes to the independent row VM, after submission."""

import argparse
import json
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory


def program(term, d=0):
    if isinstance(term, str):
        assert term in ("xs", "i")
        return term
    op, *args = term
    a, *rest = [program(p, d+1) for p in args]
    if op in ("point", "third"):
        return f'(call {"q" if op == "point" else "r"} {a})'
    if op == "pair":
        return f"(call p {a} {rest[0]})"
    if op in ("left", "right", "reduce", "flipped"):
        name = "scan" if op in ("left", "right") else "fold"
        f = "p" if op in ("left", "reduce") else "(lambda (s t0) (call p t0 s))"
        return f"({name} i {f} {a})"
    # All remaining operations preserve the input length.
    k = f"j{d}"
    if op in ("p", "q", "r"):
        expr = f"(call {op} (at {a} {k}))"
    else:
        assert op in ("+", "-", "*", "zip")
        expr = f'({"call p" if op == "zip" else op} (at {a} {k}) (at {rest[0]} {k}))'
    return f"(tabulate (length xs) (lambda ({k}) {expr}))"


def check(data, kernel, index=None):
    recipes = json.loads((index or data / "recipes.json").read_text())
    with TemporaryDirectory() as d:
        path = Path(d) / "programs.sexp"
        path.write_text("".join(f'({rec["id"]} {program(rec["tree"])})\n' for rec in recipes))
        subprocess.run(["sbcl", "--noinform", "--dynamic-space-size", "4000", "--script",
                        Path(__file__).with_suffix(".lisp").resolve(), path,
                        data / "train.sexp", data / "score.sexp"], cwd=kernel, check=True)


if __name__ == "__main__":
    opts = argparse.ArgumentParser(description=__doc__)
    opts.add_argument("data", type=Path)
    opts.add_argument("--kernel", type=Path, default=Path("v2"))
    opts.add_argument("--recipes", type=Path, help="Shared recipe set across repeated trials")
    args = opts.parse_args()
    check(args.data.resolve(), args.kernel, args.recipes)
