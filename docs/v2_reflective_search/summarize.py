"""Summarize the local separation experiments without dropping timeouts."""
import csv
import sys
from collections import defaultdict
from pathlib import Path


def summarize_separators(src):
    groups = defaultdict(list)
    for row in csv.DictReader(src):
        groups[row["family"], row["arm"]].append(row)
    print("| Family | Arm | Sound | Wrong | Cells | Grouping | Cut | Pairs | Reuses |")
    print("|---|---|---:|---:|---:|---:|---:|---:|---:|")
    for (family, arm), rows in groups.items():
        totals = [sum(int(r[k]) for r in rows) for k in
                  ("sound", "cells", "dependency", "cut", "pairs", "reuses")]
        wrong = sum(r["status"] == "solved" and r["sound"] == "0" for r in rows)
        cells = [family, arm, f"{totals[0]}/{len(rows)}", str(wrong)]
        print("| " + " | ".join(cells + [f"{v:,}" for v in totals[1:]]) + " |")


if __name__ == "__main__":
    with Path(sys.argv[1]).open() as f:
        summarize_separators(f)

