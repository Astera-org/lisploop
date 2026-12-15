"""Reconcile address search releases and stratify the independent checks."""
import argparse
from collections import defaultdict
import csv
import lzma
from pathlib import Path
import runpy

HERE = Path(__file__).resolve().parent
save = runpy.run_path(str(HERE / "archive-return.py"))["table"]


def rows(folder):
    with lzma.open(folder / "arrays.tsv.xz", "rt") as f:
        return list(csv.DictReader(f, delimiter="\t"))


def study(a):
    tallies, seen = [], {}
    for cap, suffix in ((2, ""), (20, "20")):
        groups = defaultdict(list)
        for run in a.releases:
            for r in rows(a.root / (run + suffix)):
                assert r["task"] == a.task and int(r["search"]) <= cap * 1000000
                key = cap, r["key"], r["mode"], r["view"]
                if key in seen:
                    assert seen[key] == r
                    continue
                seen[key] = r
                rank, axis, layout, rule, width = r["key"].split("-")
                extent = ("full" if axis == "nil" else "one") if a.task == "moving" else ("single" if axis.isdigit() else axis)
                for attribute, value in (("set", "all"), ("rank", rank), ("extent", extent),
                                         ("motion", layout), ("rule", rule), ("alphabet", width)):
                    groups[r["mode"], r["view"], attribute, value].append(r)
        for (mode, view, attribute, value), group in groups.items():
            control = a.reference
            if view.endswith("-rect") and a.by_contract:
                control += "-rect"
            other = [seen[cap, r["key"], mode, control] for r in group]
            if attribute == "set":
                assert len(group) == (192 if a.task == "moving" else 288)
            def solved(record):
                return record["verdict"] == "sound"
            common = [(x, y) for x, y in zip(group, other, strict=True) if solved(x) and solved(y)]
            tallies.append(dict(millions=cap, mode=mode, view=view, split=attribute, value=value, n=len(group),
                                right=sum(map(solved, group)), wrong=sum(r["verdict"] == "wrong" for r in group),
                                ambiguous=sum(r["verdict"] == "underdetermined" for r in group),
                                gained=sum(map(solved, group))-len(common), lost=sum(map(solved, other))-len(common),
                                common=len(common), base=sum(int(y["charged"]) for x, y in common),
                                treatment=sum(int(x["charged"]) for x, y in common),
                                hypotheses=len({r["program"] for r in group if solved(r)}),
                                **{k: sum(int(r[k]) for r in group) for k in
                                   ("search", "charged", "judge", "route", "rounds", "added", "oracle")}))
    save(a.out, tallies)
    if a.compare:
        assert a.out.read_bytes() == a.compare.read_bytes()


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("root", type=Path)
    cli.add_argument("out", type=Path)
    cli.add_argument("--compare", type=Path)
    cli.add_argument("--task", choices=("moving", "shifted"), default="moving")
    cli.add_argument("--reference", default="factor")
    cli.add_argument("--by-contract", action="store_true")
    cli.add_argument("--releases", nargs="+", default=["moving", "coupled"])
    study(cli.parse_args())
