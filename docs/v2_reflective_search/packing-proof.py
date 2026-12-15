"""Derive optional LP certificates and verify the dictionary bound with exact fractions."""
import argparse
from collections import defaultdict
import csv
from fractions import Fraction
from pathlib import Path


def read(file):
    with file.open() as f:
        yield from csv.DictReader(f, delimiter="\t")


def members(mask):
    while mask:
        low = mask & -mask
        yield low.bit_length()  # one-based source id
        mask -= low


def lots_at(folder):
    groups = defaultdict(list)
    for r in read(folder / "lots.tsv"):
        groups[int(r["width"])].append(r)
    return groups


def extract(groups, file):
    # This step only suggests prices. Verification below needs no LP solver.
    from scipy.optimize import linprog
    with file.open("x") as f:
        print("width", "site", "price", sep="\t", file=f)
        for w, rows in groups.items():
            cap = 2**w - int(rows[0]["n"])
            masks = [int(r["mask"]) for r in rows]
            length = max(masks).bit_length()
            costs = [-int(r["profit"]) for r in rows]
            matrix = [[1] * len(rows)] + [[(m >> k) & 1 for m in masks] for k in range(length)]
            result = linprog(costs, matrix, [cap] + [1] * length, method="highs")
            assert result.success
            for k, x in enumerate(result.ineqlin.marginals):
                price = Fraction(float(-x)).limit_denominator(100000)
                if price > 0:
                    print(w, k, price, sep="\t", file=f)


def verify(folder, file, groups):
    prices = defaultdict(dict)
    for r in read(file):
        w, site, value = int(r["width"]), int(r["site"]), Fraction(r["price"])
        assert site >= 0 and value >= 0 and site not in prices[w] and w in groups
        prices[w][site] = value
    proposals = list(read(folder / "offers.tsv"))
    chosen = sorted((int(r["slot"]), r["name"]) for r in proposals if int(r["slot"]) > 0)
    assert [i for i, _ in chosen] == list(range(1, len(chosen)+1))
    n = int(next(iter(groups.values()))[0]["n"])
    assert list(groups) == list(range(n.bit_length(), (n + len(proposals)-1).bit_length() + 1))
    value = 0
    bounds = []
    print("width", "capacity", "tax", "offers", "pairs", "slot", "sum_sites", "upper", "attained", sep="\t")
    for w, rows in groups.items():
        cap = 2**w - n
        tax = int(rows[0]["tax"])
        # Keep all estimates rational. Ignoring future definition surcharges
        # only makes this a more permissive maximization problem.
        p = prices[w]
        slot = p.get(0, 0)
        by_name = {r["name"]: r for r in rows}
        assert len(by_name) == len(rows)
        for r in rows:
            assert int(r["n"]) == n and int(r["tax"]) == tax and int(r["slope"]) >= 0
            charge = slot + sum(p.get(i, 0) for i in members(int(r["mask"])))
            assert charge >= int(r["profit"]), (w, r["name"], charge)
        use = sum(p.values()) - slot
        upper = use + cap*slot - tax
        bounds.append(upper)
        pairs = sum(bool(int(r["mask"]) & int(s["mask"])) for j,r in enumerate(rows) for s in rows[:j])
        net = None
        if w == (n + len(chosen)-1).bit_length():
            net = -tax
            seen = 0
            for index, name in chosen:
                r = by_name[name]
                mask = int(r["mask"])
                assert not (seen & mask)
                seen |= mask
                net += int(r["profit"]) - int(r["slope"]) * ((n + index - 2).bit_length() - (n - 1).bit_length())
            value = net
        print(w, cap, tax, len(rows), pairs, slot, use, upper, net if net is not None else "-", sep="\t")
    assert value == max(bounds) and value > 0
    assert f"saving {value}  " in (folder/"learn.log").read_text()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    parser.add_argument("file", type=Path)
    parser.add_argument("--extract", action="store_true")
    a = parser.parse_args()
    data = lots_at(a.folder)
    if a.extract:
        extract(data, a.file)
    verify(a.folder, a.file, data)
