"""Check the per-program, per-status and per-ledger traces before summarizing timings."""

from collections import defaultdict
import csv
import lzma
from pathlib import Path
import sys


def read(file):
    with (Path(file).open() if Path(file).is_file() else lzma.open(file + ".xz", "rt")) as f:
        return list(csv.DictReader(f, delimiter="\t"))


def total(r, key):
    return sum(int(row[key]) for row in r)


def summarize(base):
    print("All pairs must agree exactly on every cost, outcome, route and printed answer.")
    print("order view sequence condition log2_size billed elapsed cpu speedup "
          "allocated dynamic_end hit% avoided% hits misses replaced body_saved body_executed")
    for seed in ("b1901", "b2919"):
        for scope in ("deployed", "both"):
            expected = None
            for d in ("forward", "reverse"):
                name = f"{base}-{seed}-{scope}-{d}"
                traces = defaultdict(list)
                for row in read(name + ".tsv"):
                    traces[row.pop("mode")].append(row)
                for trace in traces.values():
                    trace.sort(key=lambda r: (int(r["trial"]), int(r["id"])))
                log = read(name + ".log")
                assert {r["mode"] for r in log} == set(traces) == {"off", "local", "shared"}
                assert len(log) == 3
                if expected is None:
                    expected = traces["off"]
                    assert len(expected) == 13 * 64
                    assert all((int(r["trial"]), int(r["id"])) == divmod(i, 64)
                               for i, r in enumerate(expected))
                cpu = int(next(row["cpu-us"] for row in log if row["mode"] == "off"))
                for row in log:
                    mode = row["mode"]
                    assert traces[mode] == expected
                    assert int(row["total"]) == total(expected, "total")
                    h, m, c, saved, computed = [int(row[k]) for k in
                                              ("hits", "misses", "overwritten", "avoided", "executed")]
                    assert (h == m == saved == computed == 0) == (mode == "off")
                    print(seed, scope, d, mode, row["bits"], row["total"],
                          f'{float(row["wall-us"])/1e6:.3f}', f'{float(row["cpu-us"])/1e6:.3f}',
                          f'{cpu / int(row["cpu-us"]):.3f}', row["allocated"], row["dynamic"],
                          f"{100*h/max(1,h+m):.1f}", f"{100*saved/max(1,saved+computed):.1f}",
                          h, m, c, saved, computed)


if __name__ == "__main__":
    summarize(sys.argv[1])
