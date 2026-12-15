"""Compare finite functional constraints to re-execution on exactly the same rows."""
import argparse
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
import csv
import json
import lzma
from pathlib import Path
import runpy
import subprocess

HERE = Path(__file__).resolve().parent
table = runpy.run_path(str(HERE / "archive-return.py"))["table"]
KEYS = ["b1901", "b2919", "t1901", "t2919"]


def run(key, a):
    tsv = Path(f"{a.prefix}-{key}.tsv")
    if a.run:
        command = ["sbcl", "--dynamic-space-size", "6000", "--script", HERE / a.script, key, a.states / key / "h01.sexp",
                   a.sample.with_suffix(".sexp"), str(a.budget), *a.modes]
        with tsv.open("x") as out, tsv.with_suffix(".err").open("x") as log:
            subprocess.run(command, check=True, stdout=out, stderr=log, cwd=a.run)
    with tsv.open() as handle:
        return list(csv.DictReader(handle, delimiter="\t"))


def comparable(rows):
    return [{k: v for k, v in row.items() if k != "us"} for row in rows]


def right(row):
    return row["review"] == "solved" and row["truth"] == "checked"


def wrong(row):
    return row["review"] == "solved" and row["truth"] == "wrong"


def compare(group, reference, stats):
    common = [(r, b) for r, b in zip(group, reference, strict=True) if right(r) and right(b)]
    stats.update(right=sum(map(right, group)), wrong=sum(map(wrong, group)),
                 withheld=sum(r["truth"] == "checked" and not right(r) for r in group),
                 cutoff=sum(r["result"] == "cutoff" for r in group), common=len(common),
                 common_before=sum(int(b["cells"]) + int(b["verify"]) for _, b in common),
                 common_after=sum(int(r["cells"]) + int(r["verify"]) for r, _ in common),
                 gained=sum(map(right, group)) - len(common),
                 lost=sum(map(right, reference)) - len(common),
                 new_wrong=sum(wrong(r) and not wrong(b) for r, b in zip(group, reference, strict=True)),
                 fixed=sum(wrong(b) and not wrong(r) for r, b in zip(group, reference, strict=True)))
    for field in list(group[0])[6:]:
        if field not in ("us", "setup", "program", "result"):
            stats[field] = sum(int(r[field]) for r in group)
    if "winner" in group[0]:
        stats.update(used=sum(int(r["route"]) > 0 for r in group),
                     chosen=sum(r["winner"] == "observation" for r in group),
                     accepted=sum(r["winner"] == "observation" and right(r) for r in group),
                     errors=sum(r["winner"] == "observation" and wrong(r) for r in group),
                     ambiguous=sum(r["review"] == "underdetermined" for r in group),
                     unchanged=sum(r["program"] == b["program"] for r,b in zip(group, reference, strict=True)))
    stats["total"] = stats["cells"] + stats["verify"]
    return stats


def main(a):
    a.output.mkdir(exist_ok=True, parents=True)
    tasks = json.loads(a.sample.with_suffix(".json").read_text())
    with ThreadPoolExecutor(max_workers=a.jobs) as pool:
        runs = list(pool.map(lambda k: run(k, a), KEYS))
    rows, summaries = [], []
    for key, batch in zip(KEYS, runs, strict=True):
        index = {}
        for r in batch:
            assert key == r["state"] and int(r["cells"]) <= a.budget and r["mode"] in a.modes
            assert r["truth"] in ("miss", "wrong", "checked")
            if "winner" in r:
                assert r["review"] != "unverified" and int(r["route"]) <= int(r["cells"])
                r["result"] = ("found" if r["review"] == "solved" else
                               "cutoff" if int(r["cells"]) == a.budget else "miss")
            assert (r["result"] == "found") == (r["truth"] != "miss")
            token = r["id"], r["mode"]
            assert token not in index
            index[token] = r
        assert len(index) == len(tasks) * len(a.modes)
        groups = defaultdict(list)
        for i, meta in enumerate(tasks):
            name = f"orders-{i:05d}"
            assert meta["id"] == i
            if {"project", "replay"}.issubset(a.modes):
                l, r = (index[name, m] for m in ("project", "replay"))
                if l["result"] != "cutoff" and r["result"] != "cutoff":
                    assert all(l[k] == r[k] for k in ("result", "review", "truth", "program", "attempts"))
            comparable_modes = ("pairs", "join", "prefix", "sparse")
            complete = [index[name, m] for m in comparable_modes
                        if m in a.modes and index[name, m]["result"] != "cutoff"]
            for r in complete[1:]:
                assert all(complete[0][k] == r[k] for k in ("result", "review", "truth", "program", "attempts"))
            for group in ("all", meta["group"], f'{meta["group"]}-{meta["kind"]}'):
                groups[group].append(name)
            rows.extend(index[name, mode] for mode in a.modes)
        for group, names in groups.items():
            base = [index[name, a.modes[0]] for name in names]
            for mode in a.modes:
                arm = [index[name, mode] for name in names]
                stats = dict(state=key, mode=mode, group=group, n=len(arm),
                             setup=max(int(r["setup"]) for r in arm) if group == "all" else 0)
                summaries.append(compare(arm, base, stats))
    table(a.output / "probes.tsv.xz", rows)
    table(a.output / "summary.tsv", summaries)
    totals = defaultdict(dict)
    for r in summaries:
        total = totals[r["group"], r["mode"]]
        for key, v in r.items():
            if isinstance(v, int):
                total[key] = total.get(key, 0) + v
    table(a.output / "combined.tsv", [dict(group=g, mode=m, **v) for (g, m), v in totals.items()])
    if a.compare:
        for name in ("summary.tsv", "combined.tsv"):
            assert (a.output / name).read_bytes() == (a.compare / name).read_bytes()
        with lzma.open(a.compare / "probes.tsv.xz", "rt") as f:
            assert comparable(rows) == comparable(csv.DictReader(f, delimiter="\t"))


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    for key in ("sample", "prefix", "output"):
        cli.add_argument(key, type=lambda s: Path(s).resolve())
    cli.add_argument("--run", type=Path)
    cli.add_argument("--states", type=lambda s: Path(s).resolve())
    cli.add_argument("--script", default="response-study.lisp")
    cli.add_argument("--compare", type=Path)
    cli.add_argument("--budget", type=int, default=3000000)
    cli.add_argument("--jobs", type=int, default=4)
    cli.add_argument("--modes", nargs="+", default=["execute", "replay", "project"])
    args = cli.parse_args()
    if args.run and not args.states:
        cli.error("supply the primary X5 results directory in --states")
    main(args)
