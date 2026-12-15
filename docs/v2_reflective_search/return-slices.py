"""Compact views on fixed-order X5 results. These do no model selection."""
from collections import defaultdict
from pathlib import Path
import argparse
import csv

def rows(path):
    with path.open() as f:
        return list(csv.DictReader(f, delimiter="\t"))


def save(path, items):
    with path.open("w") as f:
        fmt = csv.DictWriter(f, fieldnames=list(items[0]), delimiter="\t", lineterminator="\n")
        fmt.writeheader()
        fmt.writerows(items)


def contributions(path):
    groups = defaultdict(list)
    for row in rows(path / "margins.tsv"):
        groups[row["run"], int(row["hour"])].append(row)
    prior = {}
    for (name, hour), names in sorted(groups.items()):
        selected = {r["name"] for r in names}
        used = {r["name"] for r in names if int(r["direct"])}
        strict = {r["name"] for r in names if int(r["strict_on_test"])}
        any_gain = {r["name"] for r in names if int(r["gain"])}
        paid = {r["name"] for r in names if int(r["paid_saved"]) > 0}
        active1, used1, strict1 = prior.setdefault(name, (selected, used, strict))
        yield dict(run=name, hour=hour, active=len(selected), used=len(used),
                   in_cone=sum(int(r["any_use"]) > 0 for r in names),
                   gain=len(any_gain), gain_with_use=sum(int(r["gained_via_use"]) > 0 for r in names),
                   paid_saved=len(paid), strict=len(strict), strict_and_paid=len(strict & paid),
                   indirect_strict=len(strict - used),
                   strict_and_paid_and_used=len(strict & paid & used),
                   at_least_one_loss=sum(int(r["loss"]) > 0 or int(r["new_wrong"]) > 0 for r in names),
                   rebuild_any=sum(int(r["rebuild"]) > 0 for r in names),
                   positive_including_rebuild=sum(int(r["paid_saved"]) + int(r["rebuild"]) > 0
                                                 for r in names),
                   new=len(selected-active1), retired=len(active1-selected),
                   new_used=len(used-active1), new_strict=len(strict-active1),
                   late_born=sum(int(r["born"]) > 1 for r in names),
                   still_used=len(used1 & used), still_strict=len(strict1 & strict))


def cohorts(path):
    groups = defaultdict(list)
    for r in rows(path / "exposures.tsv"):
        if r["depth"] == "all":
            groups[r["run"], int(r["hour"])].append(r)
    for (run, hour), rr in groups.items():
        n = sum(int(r["n"]) for r in rr)
        assert [int(r["start"]) for r in rr] == list(range(0, n, 500))
        d = {k: sum(int(r[k]) for r in rr) for k in rr[0] if k not in
             ("run", "hour", "depth", "start", "end")}
        assert d["checked"] + d["wrong"] == d["accepted"]
        yield dict(run=run, hour=hour, **d)


if __name__ == "__main__":
    arg = argparse.ArgumentParser()
    arg.add_argument("inputs", type=Path, help="directory created by returns.py")
    opt = arg.parse_args()
    save(opt.inputs / "names.tsv", list(contributions(opt.inputs)))
    save(opt.inputs / "cohorts.tsv", list(cohorts(opt.inputs)))
