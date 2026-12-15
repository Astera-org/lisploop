"""Check the first quotient's candidate orders against the previous unrestricted run."""
import argparse
import csv
import lzma
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
MODELS = ("b1901", "b2919")
ORDERS = ("base", "types", "label", "reverse", "distance", "screen")


def read(path):
    with (path.open() if path.exists() else lzma.open(str(path) + ".xz", "rt")) as f:
        rows = list(csv.DictReader(f, delimiter="\t"))
    assert [int(r["id"]) for r in rows] == list(range(192))
    return rows


def audit(rows, arm, size):
    assert len({(r["setup"], r["ops"]) for r in rows}) == 1
    for r in rows:
        cap = 1000000 if size == 5 else 1250000
        assert (int(r["cap"]), int(r["size"]), r["arm"]) == (cap, size, arm)
        fit = "fit" in (r["status"], r["retry"])
        assert fit == bool(int(r["checked"])) == (r["program"] != "nil")
        assert 0 <= int(r["nodes"]) <= size
        assert 0 <= int(r["labels"]) <= int(r["first"]) <= int(r["work"]) <= cap
        assert (r["retry"] != "none") == (arm == "screen" and r["status"] != "fit")
        if r["status"] == "cutoff":
            assert int(r["first"]) == (cap * 3 // 4 if arm == "screen" else cap)
        if r["retry"] == "cutoff":
            assert int(r["work"]) == cap


def totals(rows, base):
    good = [r["checked"] == "1" for r in rows]
    before = [r["checked"] == "1" for r in base]
    common = [(r, s) for r, s, a, b in zip(base, rows, before, good) if a and b]
    # A complete level cannot lose an entire family of answers merely from ordering.
    for old, r in zip(base, rows):
        if (r["arm"] != "screen" and old["status"] in ("fit", "miss") and r["status"] in ("fit", "miss")):
            assert old["nodes"] == r["nodes"]
    cuts = sum("cutoff" in (r["status"], r["retry"]) for r in rows)
    return [sum(good), sum(r["checked"] == "-1" for r in rows),
            sum(good) - len(common), sum(before) - len(common),
            sum(int(a["work"]) for a, _ in common), sum(int(b["work"]) for _, b in common),
            cuts, sum(r["retry"] == "fit" for r in rows), rows[0]["setup"],
            *(sum(int(r[field]) for r in rows) for field in
              ("work", "labels", "postponed", "pruned", "evaluated", "judge", "cpu-us"))]


def check(folder, table):
    for model in MODELS:
        for grammar in ("active", "roots"):
            for size in (5, 12):
                for arm in ORDERS:
                    rows = read(folder / f"horizon-{model}-{grammar}-{size}-{arm}.tsv")
                    audit(rows, arm, size)
                    if arm == "base":
                        base = rows
                        if grammar == "active" and size == 5:
                            saved = read(HERE / "results/forest" / f"f2-{model}-active-online.tsv")
                            for r, old in zip(rows, saved):
                                assert r["work"] == old["search"] and r["nodes"] == old["size"]
                                assert all(r[k] == old[k] for k in ("status", "checked", "judge", "ops"))
                                assert old["program"] == ("-" if r["program"] == "nil" else r["program"])
                    table.writerow([model, grammar, size, arm, rows[0]["ops"], *totals(rows, base)])


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("folder", type=Path)
    output = csv.writer(sys.stdout, delimiter="\t", lineterminator="\n")
    output.writerow("model view bound arm names checked wrong gain loss prior_both both cutoff rescued "
                    "setup work labels postponed pruned evaluated judge cpu_us".split())
    check(cli.parse_args().folder, output)
