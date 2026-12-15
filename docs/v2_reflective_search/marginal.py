"""Account for where an additional search route pays in a paired run.

Conditioning on which route won is descriptive. Use the whole experiment
to estimate the effect of switching the route on.
"""

import csv
import lzma
from pathlib import Path
import sys


def read(prefix):
    path = Path(prefix + ".tsv")
    with path.open() if path.is_file() else lzma.open(f"{path}.xz", "rt") as f:
        return list(csv.DictReader(f, delimiter="\t"))


def report(rows, name):
    def tally(p, stat):
        return sum(int(row[p][stat]) for row in rows)
    n = len(rows)
    right = [sum(r[i]["checked"] == "1" for r in rows) for i in (0, 1)]
    wrong = [sum(r[i]["checked"] == "-1" for r in rows) for i in (0, 1)]
    mutual = [r for r in rows if r[0]["checked"] == r[1]["checked"] == "1"]
    common = [sum(int(r[i]["paid"]) for r in mutual) for i in (0, 1)]
    print(name, n, *right, *wrong, tally(0, "paid"), tally(1, "paid"), tally(1, "witness"),
          tally(0, "paid") - tally(1, "paid"), len(mutual), *common)


def main(prefix, arms):
    print("category n before after wrong_before wrong_after paid_before paid_after witness "
          "saving common common_before common_after")
    for suite in ("x4", "lifted"):
        for scheduler in ("early", "wake"):
            start = f"{prefix}-{suite}-{scheduler}-"
            for name in arms:
                rows = list(zip(read(start + "off"), read(start + name), strict=True))
                assert all(x["id"] == y["id"] for x, y in rows)
                print(suite, scheduler, name)
                report(rows, "all")
                report([r for r in rows if r[1]["route"] == "witness"], "won")
                report([r for r in rows if r[1]["route"] != "witness"], "other")
                for a, b in rows:
                    if a["checked"] == "1" and b["checked"] != "1":
                        print("loss", a["id"], a["route"], a["paid"], b["route"], b["checked"],
                              b["paid"], b["witness"], a["program"], b["program"])


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2:] or ["online"])
