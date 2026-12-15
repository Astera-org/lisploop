"""Re-run the one-eighth experiments with exact precompiled syntax reuse."""
from argparse import ArgumentParser
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from itertools import product
from pathlib import Path
import runpy

D = Path(__file__).resolve().parent
R = runpy.run_path(str(D / "production-deploy.py"))
write, collect = R["write"], R["collect"]


def cases():
    yield "validation", "n31981", "types"
    yield "validation", "n31981", "prepared"
    for name, method in product(R["NAMES"], ("off", "early", "prefix", "types", "prepared")):
        yield "held", name, method


def score(o, spec):
    # Control replay on the new implementation must be identical.
    part, name, method = spec
    key, data = collect(o, spec)
    if method in ("off", "early", "types"):
        location = Path(part) / name / method
        R["R"]["compare"](o.raw / location / "tasks.tsv", o.control / location / "tasks.tsv")
        assert (o.raw / location / "read.txt").read_bytes() == (o.control / location / "read.txt").read_bytes()
    return key, data


def tables(o, book):
    totals = {}
    changes, rows = [], []
    for (phase, name, method), new in book.items():
        if method not in ("prefix", "prepared"):
            continue
        previous = ["early"] if method == "prefix" else ["types"]
        if phase == "held":
            previous.append("off")
            if method == "prepared":
                previous.append("prefix")
        for prior in previous:
            labels = dict(panel=phase, run=name, before=prior, after=method)
            result = R["comparison"](book[phase, name, prior], new, labels, changes)
            rows.append(dict(labels, **result))
            if phase == "held":
                totals.setdefault((prior, method), Counter()).update(result)
    o.out.mkdir(parents=True)
    write(o.out / "pairs.tsv", rows)
    write(o.out / "overall.tsv", [dict(before=a, after=b, **x) for (a, b), x in totals.items()])
    write(o.out / "changes.tsv", changes)


if __name__ == "__main__":
    p = ArgumentParser(description=__doc__)
    for key in ("raw", "out", "control", "--kernel", "--functions", "--reference"):
        p.add_argument(key, type=lambda s: Path(s).resolve())
    p.add_argument("--jobs", type=int, default=2)
    p.add_argument("--resume", action="store_true")
    p.set_defaults(parent=None)
    args = p.parse_args()
    if bool(args.kernel) != bool(args.functions):
        p.error("Supply both functions and kernel to run the search")
    with ThreadPoolExecutor(max_workers=args.jobs) as pool:
        tables(args, dict(pool.map(lambda task: score(args, task), cases())))

