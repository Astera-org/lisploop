"""Verify small grammar proposals, support predictions and final outcomes."""
import argparse
import csv
import lzma
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
MODELS = ("b1901", "b2919")
CORPORA = ("early", "new")
TREATMENTS = [("base", 1)] + [(a, d) for d in (4, 2) for a in
                             ("first", "random", "calls", "types", "outputs", "pairs")]


def read(file):
    with (file.open() if file.exists() else lzma.open(str(file) + ".xz", "rt")) as f:
        return list(csv.DictReader(f, delimiter="\t"))


def symbols(row, field):
    return set(row[field].split(",")) if row[field] else set()


def audit(rows, panel, mode, scale):
    assert [int(r["id"]) for r in rows] == list(range(192 if panel == "early" else 384))
    assert all(len({r[k] for r in rows}) == 1 for k in ("index", "items", "words", "grammar"))
    width = int(rows[0]["grammar"])
    for r in rows:
        assert r["mode"] == mode and int(r["share"]) == scale and int(r["cap"]) == 1_250_000
        assert 0 <= int(r["lookup"]) <= int(r["prefix"]) <= int(r["work"]) <= 1_250_000
        assert int(r["prefix"]) - int(r["lookup"]) <= (1_250_000 - int(r["lookup"])) // scale
        first, last = r["first"], r["last"]
        picked = symbols(r, "selected")
        assert (first == "absent") == (mode == "base")
        assert len(picked) == (0 if mode == "base" else (width + scale - 1) // scale)
        if first == "fit":
            assert last == "absent" and int(r["prefix"]) == int(r["work"])
            assert symbols(r, "used") <= picked
        else:
            assert last != "absent"
        assert ("fit" in (first, last)) == (r["checked"] != "0") == (r["program"] != "nil")
        if last == "cutoff":
            assert r["work"] == r["cap"]


def stats(rows, base):
    def checked(r):
        return r["checked"] == "1"

    before = [(a, b) for a, b in zip(base, rows) if checked(a)]
    both = [(a, b) for a, b in before if checked(b)]
    covered = sum(symbols(a, "used") <= symbols(b, "selected") for a, b in before)
    correct = sum(map(checked, rows))
    bad = sum(r["checked"] == "-1" for r in rows)
    early = [r for r in rows if r["first"] == "fit"]
    return [*(int(rows[0][k]) for k in ("grammar", "items", "index", "words")),
            len(before), covered, sum(map(checked, early)), len(early) - sum(map(checked, early)),
            correct, bad, correct - len(both), len(before) - len(both),
            sum(int(a["work"]) for a, _ in both), sum(int(b["work"]) for _, b in both),
            *(sum(int(r[k]) for r in rows) for k in ("lookup", "prefix", "work", "judge", "cpu-us"))]


def analyze(folder, panels=CORPORA):
    for panel in panels:
        for model in MODELS:
            for bank in ("active", "roots"):
                for arm, divisor in TREATMENTS:
                    table = read(folder / f"retrieve-{model}-{bank}-{panel}-{arm}-{divisor}.tsv")
                    audit(table, panel, arm, divisor)
                    if arm == "base":
                        base = table
                        if panel == "early":
                            old = read(HERE / "results/horizon" / f"horizon-{model}-{bank}-12-base.tsv")
                            for r, s in zip(table, old, strict=True):
                                assert all(r[k] == s[k] for k in ("checked", "program", "work", "judge"))
                    yield [model, bank, panel, arm, divisor, *stats(table, base)]


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("folder", type=Path)
    cli.add_argument("--panel", choices=CORPORA)
    o = cli.parse_args()
    out = csv.writer(sys.stdout, delimiter="\t", lineterminator="\n")
    out.writerow("model bank data arm scale names trained index vocab before covered first first_wrong checked "
                 "wrong gain loss prior_both both lookup prefix work judge cpu_us".split())
    out.writerows(analyze(o.folder, (o.panel,) if o.panel else CORPORA))
