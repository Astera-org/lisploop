"""Compare trial caps under the same serving cap and retention rules."""
import argparse
import csv
from pathlib import Path
import runpy
import sys

HERE = Path(__file__).resolve().parent
SPLIT = runpy.run_path(str(HERE / "split.py"))


def measure(folder, order, view, tag):
    rows = []
    for variant in ((1, 5) if tag == "served" else (1, 3)):
        cap = variant if tag == "served" else 1
        path = folder / f"{tag}-{order}-{view}-{variant}"
        run = SPLIT["LOAD"](path)
        totals = SPLIT["TALLY"](run, order)
        tx, review = run[3:5]
        n = SPLIT["audit_path"](tx[":path"], cap * 1_000_000)
        assert all(0 <= x[2] <= cap * 1_000_000 for x in review[":verdicts"])
        general, bank = set(review[":general"]), set(review[":witness"])
        assert general | bank == set(SPLIT["RECORD"](run[2][":finish"])[":active"])
        assert view == "bank" or not general
        assert tx[":hits"] and tx[":misses"]
        if variant == 1:
            original, baseline = run, totals
        # A longer sweep gives aging tickets time to run before the
        # first epoch ends. Price these additional inspections explicitly.
        def acquisition(row):
            return [item for item in row[":transactions"] if item[0] in (":solve", ":abstract")]

        if tag == "served":
            assert tx[":archive"] == original[3][":archive"]
            assert acquisition(tx) == acquisition(original[3])
            assert totals["start"][":proposed"] == baseline["start"][":proposed"]
        extra = totals["training"] - totals["vetting"] - sum(v for _, _, v in acquisition(tx))
        assert extra == sum(v for k, _, v in tx[":transactions"] if k in (":lift", ":inspect", ":policy"))
        both = [(a, b) for a, b in zip(original[-193:-1], run[-193:-1])
                if a[":result"] == b[":result"] == ":checked"]
        rows.append([order, view, variant, n, tx[":archive"], totals["active"], len(general), len(bank),
                     totals["panel"], sum(r[0] == ":wrong" for r in review[":verdicts"]),
                     totals["vetting"], totals["training"], extra, totals["recheck"], SPLIT["seconds"](tx),
                     totals["right"], totals["wrong"], totals["right"] - len(both), baseline["right"] - len(both),
                     sum(x[":work"] for x, _ in both), sum(y[":work"] for _, y in both),
                     totals["search"], totals["paid"]])
    return rows


def main(tag="served"):
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("folder", type=Path)
    o = cli.parse_args()
    out = csv.writer(sys.stdout, delimiter="\t", lineterminator="\n")
    variable = "cap" if tag == "served" else "depth"
    out.writerow(f"seed view {variable} decisions archive active general bank panel panel_wrong vetting training other recheck "
                 "seconds checked wrong gain loss prior_both both search paid".split())
    for _, _, orders in SPLIT["LIB"]["RUNS"]:
        for seed in orders:
            for placement in ("only", "bank"):
                out.writerows(measure(o.folder, seed, placement, tag))


if __name__ == "__main__":
    main()
