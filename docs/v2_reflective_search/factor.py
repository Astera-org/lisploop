"""Recalculate split-reservation and marginal prices from the per-problem vectors."""

import argparse
from collections import Counter
import csv
import lzma
from pathlib import Path
import runpy
import sys

HERE = Path(__file__).resolve().parent
LIB = runpy.run_path(str(HERE / "groups.py"))
LOAD, RECORD = LIB["load"], LIB["record"]
MODES = ("regular", "exact", "doubling", "quarter")


def prices(path, seed, mode):
    file = path / f"slices-{seed}-{mode}.sexp"
    with (file.open() if file.is_file() else lzma.open(str(file) + ".xz", "rt")) as src:
        first = next(src).replace(f':seed "{seed}" :mode "{mode}"', f":seed {seed} :mode :{mode}")
        read = LIB["PARSER"]["properties"]
        header = read(first)
        assert header[":seed"] == seed and header[":mode"] == ":" + mode
        return header, [read(line) for line in src]


def improves(x, y):
    score = {":miss": 0, ":checked": 1, ":wrong": -1}
    delta = [score[a[0]] - score[b[0]] for a, b in zip(x, y, strict=True)]
    return min(delta) >= 0 and (max(delta) > 0 or
                                (cost(x) < cost(y) and cost(x, True) < cost(y, True)))


def cost(v, sound=False):
    return sum(c for s, _, c in v if not sound or s == ":checked")


def check(tab, groups):
    assert tab[":hits"] <= tab[":lookup"]
    assert tab[":paid"] + tab[":repeated"] + tab[":reserved"] - tab[":lookup"] >= sum(map(cost, groups))


def summarize(path, order, mode, saved):
    h, e = prices(path, order, mode)
    names = h[":names"]
    assert names == RECORD(saved[2][":finish"])[":admitted"]
    full, base = e[0][":full"], e[0][":base"]
    omitted = e[1:-2]
    assert [r[":omit"] for r in omitted] == list(names)
    assert bool(e[0][":improves"]) == improves(full, base)
    panel = [full, base]
    for r in omitted:
        assert bool(r[":helps"]) == improves(full, r[":trials"])
        panel.append(r[":trials"])
    val = RECORD(e[-2][":validation"])
    deploy = RECORD(e[-1][":stream"])
    trials = e[-1][":trials"]
    assert all(len(v) == 64 and all(0 <= x[2] <= 1_000_000 for x in v) for v in panel)
    assert len(trials) == 192 and all(0 <= x[2] <= 5_000_000 for x in trials)
    check(val, panel)
    check(deploy, [trials])
    prior = [(r[":result"], ".", r[":work"]) for r in saved[-193:-1]]
    if mode == "regular":
        assert full == saved[4][":verdicts"]
        assert list(trials) == prior
        assert all(r[":helps"] for r in omitted)
        assert deploy[":paid"] == saved[-1][":work"]
    both = [(a, b) for a, b in zip(prior, trials) if a[0] == b[0] == ":checked"]
    stats = Counter(r[0] for r in trials)
    old = Counter(r[0] for r in prior)
    return [order, mode, len(names), int(bool(e[0][":improves"])), sum(not r[":helps"] for r in omitted),
            sum(x[0] == ":checked" for x in full), sum(x[0] == ":wrong" for x in full),
            val[":paid"], val[":paid"] + val[":repeated"] - val[":lookup"],
            val[":hits"], val[":lookup"], val[":reserved"],
            float(val[":cpu"].replace("d", "e")),
            stats[":checked"], stats[":wrong"], stats[":checked"] - len(both), old[":checked"] - len(both),
            len(both), cost(a for a, b in both), cost(b for a, b in both),
            deploy[":paid"], deploy[":reserved"], cost(trials), float(deploy[":cpu"].replace("d", "e"))]


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("folder", type=Path)
    cli.add_argument("--original", type=Path, default=HERE / "results/x5")
    opts = cli.parse_args()
    table = csv.writer(sys.stdout, delimiter="\t", lineterminator="\n")
    table.writerow("seed mode admitted improves failed validation errors paid uncached hits probes idle cpu "
                   "stream wrong gains losses both base_both new_both stream_paid stream_idle booked_search "
                   "stream_cpu".split())
    for key, _, orders in LIB["RUNS"]:
        for seed in orders:
            original = LOAD(opts.original / f"{key}-{seed}-bank-same")
            for mode in MODES:
                table.writerow(summarize(opts.folder, seed, mode, original))
