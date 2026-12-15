"""Comparison of complete panels under different kernel revisions."""
from collections import Counter
from pathlib import Path
import argparse
import re
import runpy

tools = runpy.run_path(str(Path(__file__).with_name("scheme-summary.py")))
KEY = ["id", "mode", "control", "ground", "name", "group", "input", "output"]


def program(r):
    return re.sub(r"\(hof_[0-9]+-[0-9]+ ", "(abstract ", r["program"])


def compare(left, right):
    a = tools["comparable"](left)
    b = tools["comparable"](right)
    assert len(a) == len(b) and a
    diff = Counter()
    charges = Counter()
    decisions = []
    for x, y in zip(a, b, strict=True):
        assert all(x[k] == y[k] for k in KEY)
        assert x.keys() == y.keys()
        diff.update(k for k in x if x[k] != y[k])
        if program(x) != program(y):
            diff["ignoring-HOF-name"] += 1
        for k in ("charged", "judge", "setup"):
            charges[k] += int(y[k]) - int(x[k])
        if (x["status"], x["checked"], x["wrong"]) != (y["status"], y["checked"], y["wrong"]):
            decisions.append([*[x[k] for k in KEY[:4]], x["status"], x["program"], y["status"], y["program"]])
    print(len(a), "runs, differences by field", diff)
    print("Additional work", dict(charges))
    for line in decisions:
        print(*line, sep="\t")


if __name__ == "__main__":
    arg = argparse.ArgumentParser()
    arg.add_argument("left", type=Path)
    arg.add_argument("right", type=Path)
    opts = arg.parse_args()
    compare(opts.left, opts.right)
