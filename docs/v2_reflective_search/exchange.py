"""Change only the search depth after reproducing the learner."""
from argparse import ArgumentParser
from pathlib import Path
import csv
import runpy
import sys

HERE = Path(__file__).resolve().parent
SPLIT = runpy.run_path(str(HERE / "split.py"))
LOAD, TALLY = (SPLIT[k] for k in ("LOAD", "TALLY"))


def summarize(folder, original):
    report = csv.writer(sys.stdout, delimiter="\t", lineterminator="\n")
    report.writerow("seed view fit serve active checked wrong gain loss both_one both_three search paid".split())
    for _, _, orders in SPLIT["LIB"]["RUNS"]:
        for order in orders:
            for view in ("only", "bank"):
                for fit in (1, 3):
                    key = f"{order}-{view}-{fit}"
                    runs = [LOAD(original / f"checkout-{key}"), LOAD(folder / f"exchange-{key}")]
                    for rows in runs:
                        rows[3].pop(":cpu")
                    assert runs[0][:5] == runs[1][:5]
                    if fit == 3:
                        runs.reverse()
                    originally, changed = runs
                    two = [(x, y) for x, y in zip(originally[-193:-1], changed[-193:-1], strict=True)
                           if x[":result"] == y[":result"] == ":checked"]
                    base = TALLY(originally, order)
                    for serve, values in zip((1, 3), runs):
                        data = TALLY(values, order)
                        report.writerow([order, view, fit, serve, data["active"], data["right"], data["wrong"],
                                         data["right"] - len(two), base["right"] - len(two),
                                         sum(x[":work"] for x, y in two), sum(y[":work"] for x, y in two),
                                         data["search"], data["paid"]])


if __name__ == "__main__":
    p = ArgumentParser(description=__doc__)
    p.add_argument("folder", type=Path)
    p.add_argument("--prior", type=Path)
    o = p.parse_args()
    summarize(o.folder, o.prior or o.folder.parent / "checkout")
