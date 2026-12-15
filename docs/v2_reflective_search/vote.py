#!/usr/bin/env python3
"""Compare both observed votes and the crossed admission decisions in vote.lisp."""

import argparse
import csv
import itertools
import lzma
from pathlib import Path


RANK = {"checked": 1, "miss": 0, "wrong": -1}
PAIRS = ("earlier", "shared")


def read(path):
    with path.open() as stream:
        rows = list(csv.DictReader(stream, delimiter="\t"))
    assert len(rows) == 512
    return rows


def validate(rows, engine, implementation, scope, limit):
    sides = []
    for dropped in (0, 1):
        case = [r for r in rows if r["scope"] == scope and int(r["limit"]) == limit
                and int(r["remove"]) == dropped]
        assert [int(r["position"]) for r in case] == list(range(64))
        assert all(r["engine"] == engine and r["implementation"] == implementation
                   and int(r["step"]) == (106 if scope == "earlier" else 108)
                   and 0 <= int(r["search"]) <= limit and int(r["search"]) <= int(r["paid"])
                   and r["verdict"] in RANK and not r["general"] for r in case)
        assert len(set(r["witness"] for r in case)) == 1
        sides.append(case)
    full, minus = sides
    names = set(full[0]["witness"].split(","))
    rest = set(minus[0]["witness"].split(","))
    assert rest <= names and names - rest == {"disc00079", "disc00081"}
    assert all(x["id"] == y["id"] for x, y in zip(full, minus))
    assert len(set(x["id"] for x in full)) == 64 and int(full[55]["id"]) == 6
    return full, minus


def summarize(rows, engine, implementation, scope, limit):
    full, minus = validate(rows, engine, implementation, scope, limit)
    changes = []
    improvements, vetoes = [], []
    common = total = paid = 0
    for with_name, without in zip(full, minus):
        prior = without["verdict"]
        after = with_name["verdict"]
        saving = int(without["search"]) - int(with_name["search"])
        total += saving
        paid += int(without["paid"]) - int(with_name["paid"])
        if after == prior == "checked":
            common += saving
        if after != prior:
            (improvements if RANK[after] > RANK[prior] else vetoes).append(with_name["position"])
        if after != prior or with_name["position"] == "55":
            changes.append(dict(engine=engine, implementation=implementation, scope=scope, limit=limit,
                                position=with_name["position"], case=with_name["id"],
                                before=prior, after=after, first_before=without["prefix"],
                                first_after=with_name["prefix"], work_before=without["search"],
                                work_after=with_name["search"], winner_before=without["winner"],
                                winner_after=with_name["winner"]))
    keep = not vetoes and (bool(improvements) or (total > 0 and common > 0))
    if limit == 1_000_000 and engine == implementation == scope:
        assert keep == (scope == "earlier")
    row = dict(engine=engine, implementation=implementation, scope=scope, limit=limit,
               names=len(full[0]["witness"].split(",")), keep=int(keep),
               improvements=",".join(improvements), vetoes=",".join(vetoes),
               search_saved=total, mutual_saved=common, paid_saved=paid)
    for side, label in ((minus, "without"), (full, "with")):
        for verdict in ("checked", "wrong"):
            row[f"{label}_{verdict}"] = sum(x["verdict"] == verdict for x in side)
    return row, changes


def save(path, rows):
    with path.open("w") as f:
        w = csv.DictWriter(f, fieldnames=list(rows[0]), delimiter="\t", lineterminator="\n")
        w.writeheader()
        w.writerows(rows)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("votes", type=Path)
    p.add_argument("out", type=Path)
    p.add_argument("--pack", action="store_true")
    args = p.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    results, differences = [], []
    for engine, implementation in itertools.product((*PAIRS, "off"), PAIRS):
        path = args.votes / f"{engine}-{implementation}.tsv"
        rows = read(path)
        for scope, limit in itertools.product(PAIRS, (1_000_000, 5_000_000)):
            row, changes = summarize(rows, engine, implementation, scope, limit)
            results.append(row)
            differences.extend(changes)
        if args.pack:
            (args.out / (path.name + ".xz")).write_bytes(lzma.compress(path.read_bytes()))
    save(args.out / "votes.tsv", results)
    save(args.out / "changes.tsv", differences)


if __name__ == "__main__":
    main()
