"""Check X5 service receipts, old controls, transfer between hours and paired costs."""
from argparse import ArgumentParser
from collections import defaultdict
from itertools import product
import json
from pathlib import Path
import runpy

HERE = Path(__file__).resolve().parent
tools = runpy.run_path(str(HERE / "service.py"))
old = runpy.run_path(str(HERE / "joined.py"))
read = old["ch"]["table"]
write = old["ar"]["table"]
groups = ("transfer", "shift")
keys = tools["STATES"]
modes = tools["MODES"]
hours = tools["HOURS"]
counts = ("cells", "verify", "judge", "route", "sites", "checks", "reuse", "permuted", "empty",
          "calls", "bodies", "replayed", "wake")


def old_records(base):
    records = {}
    for folder, view, mode in (("back", "native", "deployed"), ("joined", "joined", "direct")):
        for r in read(base / folder / "decisions.tsv.xz"):
            if r["view"] == view and r["task"].startswith(groups):
                records[r["state"], mode, r["task"]] = r
    assert len(records) == 2 * len(keys) * 480
    return records


def check_control(r, original):
    pair = {"review": "status", "truth": "verdict", "winner": "winner", "program": "program",
            "judge": "judge", "verify": "verify", "cells": "search", "names": "size"}
    a = original[r["state"], r["mode"], r["id"]]
    return [k for k, f in pair.items() if a[f] != r[k]]


def inputs(opts):
    original = old_records(opts.results)
    all_rows = {}
    control = []
    for hour, mode, key in product(hours, modes, keys):
        name = f"{key}-{hour}"
        file = opts.raw / f"{name}-{mode}.tsv"
        if not file.exists() and opts.partial:
            continue
        assert not file.with_suffix(".err").read_bytes(), file
        rows = read(file)
        if opts.partial and len(rows) < 480:
            continue
        assert len(rows) == 480
        assert all(r["state"] == name and r["mode"] == mode for r in rows)
        mismatches = defaultdict(int)
        for r in rows:
            assert r["review"] != "unverified" and r["truth"] in ("miss", "checked", "wrong")
            assert 0 <= int(r["route"]) <= int(r["cells"]) <= 5000000
            assert (r["review"] == "solved") == (r["truth"] != "miss")
            assert (r["program"] != "nil") or r["truth"] == "miss"
            if mode in ("deployed", "direct"):
                assert not int(r["route"])
                if hour == "01":
                    for field in check_control(r, original):
                        mismatches[field] += 1
        if mode in ("deployed", "direct") and hour == "01":
            print("Earlier control", name, mode, dict(mismatches))
            control.append(dict(state=name, mode=mode, cases=len(rows), differences=str(dict(mismatches))))
        all_rows[key, hour, mode] = {r["id"]: r for r in sorted(rows, key=lambda x: x["id"])}
    if not opts.partial:
        assert all(r["differences"] == "{}" for r in control), control
    return all_rows, control


def cost(row):
    return int(row["cells"]) + int(row["verify"])


def summarize(arm, base, header):
    def indexes(rows, truth):
        return {i for i, r in rows.items() if r["truth"] == truth}
    good, bad = (indexes(arm, t) for t in ("checked", "wrong"))
    before, prior = (indexes(base, t) for t in ("checked", "wrong"))
    common = good & before
    result = dict(**header, n=len(arm), checked=len(good), wrong=len(bad), common=len(common),
                  gained=len(good-before), lost=len(before-good), new_wrong=len(bad-prior),
                  fixed=len(prior-bad), fixed_right=len(prior & good),
                  common_before=sum(cost(base[i]) for i in common),
                  common_after=sum(cost(arm[i]) for i in common),
                  total=sum(map(cost, arm.values())),
                  saving=sum(map(cost, base.values()))-sum(map(cost, arm.values())),
                  offered=sum(r["winner"] == "observation" for r in arm.values()),
                  hits=sum(arm[i]["winner"] == "observation" for i in good),
                  errors=sum(arm[i]["winner"] == "observation" for i in bad),
                  changed=sum(r["program"] != base[i]["program"] for i, r in arm.items()))
    for k in counts:
        result[k] = sum(int(r[k]) for r in arm.values())
    return result


def calculate(source, tasks):
    index = json.loads((tasks / "x5/index.json").read_text())
    panels = {"all": sorted(k for k in index if k.startswith(groups)), **old["clean_panels"](tasks)}
    for g in groups:
        panels[g] = [k for k in panels["all"] if k.startswith(g)]
    for depth in (2, 3, 5, 6):
        panels["depth-" + str(depth)] = [k for k in panels["all"] if index[k]["depth"] == depth]
    rows, summaries, startup = [], [], []
    for (state, hour, mode), arm in source.items():
        assert sorted(arm) == panels["all"]
        a = dict(state=state, hour=hour, mode=mode)
        rows.extend(arm.values())
        startup.append(dict(**a, setup=max(int(r["setup"]) for r in arm.values()),
                            higher_min=min(int(r["higher"]) for r in arm.values()),
                            higher_max=max(int(r["higher"]) for r in arm.values())))
    # Do not count the same calibration/setup again for every slice.
    for hour, mode in product(hours, modes):
        compare = [(hour, prior) for prior in ("deployed", "direct", "site", "both")]
        if hour == "10":
            compare.append(("01", mode))
        for old_hour, ref in compare:
            for tag, members in [*((k, [k]) for k in keys), ("all", keys)]:
                if any((k, hour, mode) not in source or (k, old_hour, ref) not in source for k in members):
                    continue
                for group, ids in panels.items():
                    a = dict(state=tag, hour=hour, mode=mode, base_hour=old_hour, base=ref, group=group)
                    def take(h, m):
                        return {(k, i): source[k, h, m][i] for k in members for i in ids}
                    summaries.append(summarize(take(hour, mode), take(old_hour, ref), a))
    return rows, summaries, startup


def main(opts):
    source, control = inputs(opts)
    rows, summaries, startup = calculate(source, opts.tasks)
    opts.out.mkdir(parents=True, exist_ok=True)
    for file, data in (("decisions.tsv.xz", rows), ("control.tsv", control), ("summary.tsv", summaries),
                       ("setup.tsv", startup)):
        if opts.partial and not data:
            continue
        write(opts.out / file, data)
        if opts.compare:
            def stable(folder):
                return [{k: v for k, v in r.items() if k != "us"} for r in read(folder/file)]
            assert stable(opts.out) == stable(opts.compare), file


if __name__ == "__main__":
    p = ArgumentParser(description=__doc__)
    for k in ("raw", "tasks", "results", "out"):
        p.add_argument(k, type=Path)
    p.add_argument("--partial", action="store_true")
    p.add_argument("--compare", type=Path)
    main(p.parse_args())
