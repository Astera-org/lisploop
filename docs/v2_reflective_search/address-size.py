"""Does the larger address grammar have any additional recurrent explanations?"""
import argparse
from collections import Counter
import lzma
from pathlib import Path
import runpy
import subprocess

HERE = Path(__file__).resolve().parent
table = runpy.run_path(str(HERE / "archive-return.py"))["table"]
load = runpy.run_path(str(HERE / "partition.py"))["load"]


def trials(args, size):
    src = args.inputs / (str(size) + ".sexp")
    if args.run:
        args.inputs.mkdir(exist_ok=True, parents=True)
        with src.open("x") as raw:
            subprocess.run(["sbcl", "--dynamic-space-size", "6000", "--script", HERE / "value-support.lisp",
                            args.data.resolve() / "development.sexp", "masks", str(size)],
                           cwd=args.run, stdout=raw, check=True)
    entries = load(str(src.with_suffix("")))
    assert [r[":id"] for r in entries] == list(range(200))
    for r in entries:
        bill = Counter({k: v for k, _, v in r[":charges"]})
        assert sum(bill.values()) == r[":cost"] <= 20_000_000
        assert r[":status"] in {":shape", ":limit", ":complete", ":supported"}
        yield dict(id=r[":id"], size=size, cost=r[":cost"], status=r[":status"][1:],
                   direct=int(bool(r[":direct"])), recurrent=int(bool(r[":supported"])),
                   columns=r[":columns"], tried=r[":tried"], skipped=r[":avoided"],
                   conflicts=r[":conflicts"], eligible=r[":eligible"])
    (args.out / (str(size) + ".sexp.xz")).write_bytes(lzma.compress(src.read_bytes()))


def study(args):
    args.out.mkdir(parents=True, exist_ok=True)
    rows, totals = [], []
    for size in (3, 5):
        group = list(trials(args, size))
        rows.extend(group)
        ids = {r["id"] for r in group if r["recurrent"]}
        if size == 3:
            base = ids
        totals.append(dict(size=size, limited=sum(r["status"] == "limit" for r in group),
                           missed_shape=sum(r["status"] == "shape" for r in group),
                           **{k: sum(r[k] for r in group) for k in ("direct", "recurrent", "columns", "tried",
                                                                   "skipped", "conflicts", "eligible", "cost")},
                           gained=len(ids-base), lost=len(base-ids)))
    table(args.out / "index-width.tsv", totals)
    table(args.out / "support.tsv", rows)
    if args.compare:
        for name in ("index-width.tsv", "support.tsv", "3.sexp.xz", "5.sexp.xz"):
            assert (args.out / name).read_bytes() == (args.compare / name).read_bytes()


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("inputs", type=Path)
    p.add_argument("out", type=Path)
    p.add_argument("--run", type=Path)
    p.add_argument("--data", type=Path)
    p.add_argument("--compare", type=Path)
    study(p.parse_args())
