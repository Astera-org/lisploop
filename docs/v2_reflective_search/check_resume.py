"""Check the entire X5 journal and state, excluding measurements of time and storage."""

import argparse
from pathlib import Path
import re

TIMES = re.compile(rb" :(?:cpu|wall|new-time|allocated|dynamic) [^ )]+")


def canonicalized(path):
    return [TIMES.sub(b"", line) for line in path.read_bytes().splitlines()
            if not line.startswith(b"; sha256 ")]


def check(left, right):
    files = ["manifest.json", "events.sexp", "state.sexp"]
    if any((p / "pass1.sexp").exists() for p in (left, right)):
        files.append("pass1.sexp")
    for name in files:
        a, b = (canonicalized(path / name) for path in (left, right))
        if len(a) != len(b):
            raise SystemExit(f"{name} has different lengths {len(a)} and {len(b)}")
        for i, (x, y) in enumerate(zip(a, b), 1):
            if x != y:
                k = next((j for j in range(min(len(x), len(y))) if x[j] != y[j]), min(len(x), len(y)))
                raise SystemExit(f"{name} line {i} byte {k} differs {x[k:k+80]} {y[k:k+80]}")
        print(f"{name} agrees ({len(a)} lines)")


if __name__ == "__main__":
    cli = argparse.ArgumentParser()
    cli.add_argument("continuous", type=Path)
    cli.add_argument("resumed", type=Path)
    opts = cli.parse_args()
    check(opts.continuous, opts.resumed)
