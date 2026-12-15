"""Audit every new bid including its provenance, price and per-name reviews."""
from argparse import ArgumentParser
from pathlib import Path
import csv
import runpy
import sys
import lzma

HERE = Path(__file__).resolve().parent
CONFLICTS = runpy.run_path(str(HERE / "conflicts.py"))
P = CONFLICTS["PANELS"]
LOAD, RECORD = P["LOAD"], P["RECORD"]
parse = P["SPLIT"]["LIB"]["PARSER"]["properties"]


def summarize(folder, prior):
    report = csv.writer(sys.stdout, delimiter="\t", lineterminator="\n")
    keys = ("seed panel arm initial omit accepted opening decisions active panel_right panel_wrong "
            "admission recheck checked wrong gain loss both_prior both search paid")
    report.writerow(keys.split())
    for seed in P["ORDERS"]:
        _, plain = CONFLICTS["read"](prior / "conflicts", seed, "plain")
        _, full = CONFLICTS["read"](prior / "conflicts", seed, "wide")
        for mode, n in (("base", 64), ("both", 256)):
            old = LOAD(prior / "panels" / f"panels-{seed}-{mode}")
            ref = old[-1][":scores"]
            groups = RECORD(old[1][":start"])[":groups"]
            ok = set(nm for item in groups for nm in item)
            for treatment in ("all", "trim"):
                stem = f"rescue-{seed}-{mode}-{treatment}"
                log = folder / f"{stem}.log"
                with (log.open() if log.is_file() else lzma.open(str(log) + ".xz", "rt")) as src:
                    changes = parse(src.read())
                init = changes[":bid"]
                assert set(init) <= ok
                trials = LOAD(folder / stem)
                assert trials[0] == old[0] and trials[-2][":plain"] == old[-2][":plain"]
                assert RECORD(trials[1][":start"])[":groups"] == (init, *groups)
                first = trials[2]
                assert first[":name"] == init and first[":mode"] == ":groups"
                trace = [RECORD(row) for row in changes[":trace"]]
                indices = [i for i in range(n) if full[i][":verdict"] == ":wrong" and plain[i][":verdict"] != ":wrong"]
                assert [row[":at"] for row in trace] == (indices if treatment == "trim" else [])
                cuts = []
                for item in trace:
                    truth = full[item[":at"]]
                    assert item[":calls"] == truth[":calls"] and item[":work"] == truth[":paid"]
                    if item[":omit"]:
                        assert item[":omit"] == max(item[":scores"], key=lambda pair: pair[2])[0]
                        cuts.append(item[":omit"])
                assert not set(cuts).intersection(init)
                assert set(init) == ok if not cuts else set(init) < ok
                assert changes[":cost"] >= sum(x[":work"] for x in trace)
                row, baseline = P["audit"](folder, seed, mode, prior / "served", prior / "credit", stem)
                scores = trials[-1][":scores"]
                common = [(a, b) for a, b in zip(ref, scores, strict=True) if a[0] == b[0] == ":checked"]
                report.writerow([seed, n, treatment, len(init), ",".join(cuts), int(bool(first[":keep"])),
                                 changes[":cost"], row[3], row[4], *row[7:11], *row[12:14],
                                 row[12] - len(common), sum(x[0] == ":checked" for x in ref) - len(common),
                                 sum(a[2] for a, b in common), sum(b[2] for a, b in common), *row[-2:]])


if __name__ == "__main__":
    p = ArgumentParser(description=__doc__)
    p.add_argument("folder", type=Path)
    p.add_argument("--prior", type=Path)
    o = p.parse_args()
    summarize(o.folder, o.prior or o.folder.parent)
