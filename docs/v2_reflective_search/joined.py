"""Reunite closed operations and their type instances, then remove recipe collisions offline."""

import argparse
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
import lzma
from pathlib import Path
import random
import runpy

HERE = Path(__file__).resolve().parent
ch = runpy.run_path(str(HERE / "choice.py"))
ar = ch["ar"]
ov = runpy.run_path(str(HERE / "overlap.py"))


def clean_panels(tasks):
    frames = ov["seq"].make_inputs(random.Random(20261212), ["xs", "ys"], rows=64, lo_len=0, hi_len=9)
    clean, historical, _ = ov["cases"]((frames, ov["gen"]["exchange"](frames)), tasks)
    ids = lambda subset: sorted(subset | {i.replace("transfer-", "shift-") for i in subset})
    assert len(clean) == 224 and len(historical) == 212
    return {"independent": ids(clean), "also-x4": ids(historical)}


def analysis(opts):
    source = defaultdict(dict)
    for r in ch["table"](opts.back / "decisions.tsv.xz"):
        for k in ("search", "verify", "judge", "setup", "total", "cpu-us", "size"):
            r[k] = int(r[k])
        source[r["state"], r["view"]][r["task"]] = r
    prices, contrasts, trace, bills, records = [], [], [], [], []
    independent = clean_panels(opts.tasks)
    for state in ar["STATES"]:
        combined = {}
        panels = {}
        for group in ar["FAMILIES"]:
            rows, log = ar["read"](group, getattr(opts, group), state, "joined")
            for k in sorted(rows):
                records.append(rows[k])
            combined.update(rows)
            panels.update(ar["subsets"](group, rows))
            trace.extend(f"{state}\t{group}\t" + line for line in log)
            bills.append(dict(state=state, group=group, activation=max(r["setup"] for r in rows.values())))
        panels.update(independent)
        panels["mixed"] = sorted(panels["x5-test"] + panels["compose"])
        panels["mixed-new"] = sorted(panels["independent"] + panels["compose"])
        assert len(combined) == 1141
        source[state, "joined"] = combined
        for view in ar["VIEWS"] + ("joined",):
            given = source["solo" if view == "cold" else state, view]
            assert given.keys() == combined.keys()
            assert all(given[i]["sig"] == combined[i]["sig"] for i in given)
            for sample, ids in panels.items():
                counts = ar["counts"](given, ids)
                # Specialized function and ground arguments can co-occur.
                counts["both"] = sum("(specialized_" in given[i]["program"] and
                                     "(disc" in given[i]["program"] and
                                     given[i]["verdict"] == "checked" for i in ids)
                counts["both_new"] = sum("(specialized_" in given[i]["program"] and
                                         "(element_" in given[i]["program"] and
                                         given[i]["verdict"] == "checked" for i in ids)
                prices.append(dict(state=state, view=view, panel=sample, **counts))
                if view != "joined":
                    same = sum(given[i]["program"] == combined[i]["program"] and
                               given[i]["verdict"] == "checked" for i in ids)
                    contrasts.append(dict(state=state, before=view, panel=sample, same=same,
                                          **ar["pair"](given, combined, ids)))
    opts.out.mkdir(exist_ok=True, parents=True)
    for k, data in (("summary.tsv", prices), ("pairs.tsv.xz", contrasts),
                    ("decisions.tsv.xz", records), ("setup.tsv", bills)):
        ar["table"](opts.out / k, data)
    (opts.out / "views.txt.xz").write_bytes(lzma.compress(("\n".join(trace) + "\n").encode()))
    if opts.compare:
        for file in ("setup.tsv", "pairs.tsv.xz", "views.txt.xz"):
            assert (opts.out / file).read_bytes() == (opts.compare / file).read_bytes()
        for file in ("summary.tsv", "decisions.tsv.xz"):
            def data_at(folder):
                return [{k: v for k, v in r.items() if k != "cpu-us"} for r in ch["table"](folder / file)]
            assert data_at(opts.out) == data_at(opts.compare)
    print(len(records), "decisions and", len(contrasts), "contrasts")


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    for field in ("back", "x5", "typed", "out"):
        p.add_argument(field, type=Path)
    p.add_argument("--run", type=Path, help="join1/v2")
    p.add_argument("--initial", type=Path)
    p.add_argument("--inputs", type=Path)
    p.add_argument("--jobs", type=int, default=1)
    p.add_argument("--tasks", type=Path, default=HERE.parents[1] / "v2/gates/results/tasks")
    p.add_argument("--compare", type=Path)
    opt = p.parse_args()
    if opt.run:
        opt.x5.mkdir(parents=True)
        opt.typed.mkdir(parents=True)
        with ThreadPoolExecutor(max_workers=opt.jobs) as ex:
            pending = [ex.submit(ar["run"], opt, g, s, "joined")
                       for g in ar["FAMILIES"] for s in ar["STATES"]]
            for item in pending:
                item.result()
    analysis(opt)
