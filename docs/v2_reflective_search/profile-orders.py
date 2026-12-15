"""Compare two scheduler implementations. Profile percentages include descendants."""
from pathlib import Path
import argparse
import csv
import lzma
import runpy
import subprocess

ROOT = Path(__file__).resolve().parent
ch = runpy.run_path(str(ROOT / "choice.py"))
CASES = ("t2919-joined", "b1901-joined", "t2919-archive", "t2919-native")
KEYS = ("sb-impl::stable-sort-list", "cheapest-step", "problem-next-cost", "least-cost-above",
        "effective-route-cost", "apply-op-column", "raw-enumerate")


def collect(folder, key, a, build):
    prefix = folder / key
    if a.run:
        state, mode = key.split("-")
        file = a.copies / f"{state}-01.sexp" if mode == "native" else a.initial / state / "h01.sexp"
        folder.mkdir(exist_ok=True, parents=True)
        with prefix.with_suffix(".prf").open("x") as out, prefix.with_suffix(".log").open("x") as log:
            subprocess.run(["sbcl", "--dynamic-space-size", "7000", "--script", ROOT / "profile-orders.lisp",
                            state + "-01", file.resolve(), mode, "0", "48"],
                           cwd=a.run / build / "v2", stdout=out, stderr=log, check=True)
    lines = prefix.with_suffix(".prf").read_text().splitlines()
    rows = list(csv.DictReader(lines[:49], delimiter="\t"))
    assert len(rows) == 48 and len({r["task"] for r in rows}) == 48 and not lines[49]
    stats = dict(trial=key, build=build, samples=int(lines[50].split()[-1]),
                 cpu_us=sum(int(r["cpu-us"]) for r in rows))
    numbers = {}
    for line in lines[51:]:
        data = line.split(maxsplit=8)
        if len(data) == 9 and data[0].isdigit():
            numbers[data[-1]] = data[4]
    stats.update({k: numbers.get(k, 0) for k in KEYS})
    return rows, stats


def summary(a):
    pairs, reports = [], []
    for key in CASES:
        left, s = collect(a.before, key, a, "views1")
        right, t = collect(a.after, key, a, "steps1")
        reports.extend((s, t))
        for x, y in zip(left, right, strict=True):
            a1, a2 = x.pop("cpu-us"), y.pop("cpu-us")
            assert x == y
            pairs.append(dict(**x, before=a1, after=a2))
    rows = []
    if a.measured:
        def index(path):
            return {(r["state"], r["policy"], r["task"]): r for r in ch["table"](path / "decisions.tsv.xz")}
        old, new = index(a.orders), index(a.measured)
        assert len(old) == 11312 and old.keys() == new.keys()
        counts = {}
        for k, source in old.items():
            dest = new[k]
            before, after = int(source.pop("cpu-us")), int(dest.pop("cpu-us"))
            assert source == dest
            combined = counts.setdefault(k[1], [0, 0, 0])
            combined[0] += 1
            combined[1] += before
            combined[2] += after
        rows = [dict(policy=k, count=n, before=x, after=y) for k, (n, x, y) in counts.items()]
    a.out.mkdir(exist_ok=True, parents=True)
    tab = ch["ar"]["table"]
    tab(a.out / "profile.tsv", reports)
    tab(a.out / "matched.tsv.xz", pairs)
    if rows:
        tab(a.out / "timing.tsv", rows)
    if a.compare:
        def normalized(base):
            with lzma.open(base / "matched.tsv.xz", "rt") as f:
                return [{k: v for k, v in r.items() if k not in ("before", "after")}
                        for r in csv.DictReader(f, delimiter="\t")]
        assert normalized(a.compare) == normalized(a.out)
    print(len(pairs), "profiled decisions identical,", sum(r["count"] for r in rows), "other trials identical")


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    for item in ("before", "after", "out"):
        p.add_argument(item, type=Path)
    p.add_argument("--run", type=Path, help="Parent of views1 and steps1.")
    p.add_argument("--copies", type=Path)
    p.add_argument("--initial", type=Path)
    p.add_argument("--orders", type=Path, default=ROOT / "results/orders")
    p.add_argument("--measured", type=Path)
    p.add_argument("--compare", type=Path)
    summary(p.parse_args())
