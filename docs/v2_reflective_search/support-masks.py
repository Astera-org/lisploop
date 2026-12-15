"""Validate the finite dependency diagnostic with the same candidate order."""
import argparse
from collections import Counter
import lzma
from pathlib import Path
import runpy
import subprocess

HERE = Path(__file__).resolve().parent
ar = runpy.run_path(str(HERE / "archive-return.py"))
p = runpy.run_path(str(HERE / "partition.py"))
ARMS = ("direct", "cuts", "masks")


def run(a):
    a.inputs.mkdir(parents=True)
    samples = a.run.resolve() / "development.sexp"
    for mode in (*ARMS, "reference"):
        args = ["mask-reference.lisp"] if mode == "reference" else ["value-support.lisp", samples, mode]
        with (a.inputs / (mode + ".sexp")).open("x") as out:
            subprocess.run(["sbcl", "--dynamic-space-size", "6000", "--script", HERE / args[0], *args[1:]],
                           cwd=a.kernel, check=True, stdout=out)


def compare(a):
    a.out.mkdir(exist_ok=True, parents=True)
    arms = [p["load"](str(a.inputs / k)) for k in ARMS]
    flat = []
    assert len(arms[0]) == 200
    for direct, cuts, masks in zip(*arms, strict=True):
        shared = set(cuts) - {":charges", ":cost", ":conflicts", ":avoided"}
        for k in shared:
            assert direct[k] == cuts[k] == masks[k], (k, direct[":id"])
        for k in (":conflicts", ":avoided"):
            assert cuts[k] == masks[k]
        assert masks[":status"] != ":limit"
        for mode, row in zip(ARMS, (direct, cuts, masks)):
            fees = Counter({k: n for k, _, n in row[":charges"]})
            assert sum(fees.values()) == row[":cost"] <= 20_000_000
            flat.append(dict(id=row[":id"], arm=mode, status=row[":status"][1:], columns=row[":columns"],
                             tried=row[":tried"], avoided=row[":avoided"], conflicts=row[":conflicts"],
                             eligible=row[":eligible"], supported=int(bool(row[":supported"])),
                             quotient=fees[":dependency"], pair=fees[":cut"], bits=fees[":masks"], cost=row[":cost"]))
    total = []
    for mode in ARMS:
        choices = [r for r in flat if r["arm"] == mode]
        total.append(dict(arm=mode, **{k: sum(row[k] for row in choices) for k in choices[0]
                                       if k not in ("arm", "id", "status")}))
    ar["table"](a.out / "grids.tsv", flat)
    ar["table"](a.out / "summary.tsv", total)
    for mode in ARMS:
        compressed = (mode + ".sexp.xz")
        raw = (a.inputs / (mode + ".sexp")).read_bytes()
        if mode != "masks":
            source = HERE / "results/value" / compressed
            assert raw == lzma.decompress(source.read_bytes())
        else:
            (a.out / compressed).write_bytes(lzma.compress(raw))
    report = (a.inputs / "reference.sexp").read_text()
    assert report.startswith("420 frames")
    (a.out / "reference.txt").write_text(report)
    if a.compare:
        for name in ("grids.tsv", "summary.tsv", "masks.sexp.xz", "reference.txt"):
            assert (a.out / name).read_bytes() == (a.compare / name).read_bytes(), name
    print(report.strip())
    print((a.out / "summary.tsv").read_text(), end="")


if __name__ == "__main__":
    cli = argparse.ArgumentParser()
    cli.add_argument("inputs", type=Path)
    cli.add_argument("out", type=Path)
    cli.add_argument("--run", type=Path, help="value-support directory")
    cli.add_argument("--kernel", type=Path)
    cli.add_argument("--compare", type=Path)
    args = cli.parse_args()
    if args.run:
        run(args)
    compare(args)
