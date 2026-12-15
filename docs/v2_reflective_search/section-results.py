"""Additional paired comparisons after recurrence-report.py validates the 24 runs."""
import argparse
from collections import defaultdict
import csv
import io
from itertools import product
import json
from pathlib import Path
import runpy
import subprocess

HERE = Path(__file__).resolve().parent
rr = runpy.run_path(str(HERE / "recurrence-report.py"))
save = runpy.run_path(str(HERE / "archive-return.py"))["table"]
METHODS = {"same2": "off", "price2": "net", "local2": "gross"}
WORLDS = [kind + w for kind, w in product(("direct", "indirect"), "AB")]
SEEDS = (10193, 12409)


def base(args, tag, world):
    root = (args.root / tag / tag) if args.restored else args.root
    return Path(str(root) + "-" + world) / "v2"


def case(args, tag, world, seed):
    return base(args, tag, world) / "gates/results" / (tag + str(seed))


def section_prices(args, tag):
    cmd = ["sbcl", "--script", HERE / "section-log.lisp"]
    for w, s in product(WORLDS, SEEDS):
        cmd += [f"{w}-{s}", str(case(args, tag, w, s).resolve()) + "/"]
    out = subprocess.run(cmd, check=True, cwd=base(args, tag, WORLDS[0]), stdout=subprocess.PIPE, text=True)
    for row in csv.DictReader(io.StringIO(out.stdout), delimiter="\t"):
        assert METHODS[tag] != "off"
        if int(row["selected"]) and METHODS[tag] == "net":
            assert int(row["net"]) > 0
        assert int(row["gross"]) > int(row["net"])
        yield dict(method=METHODS[tag], **row)


def details(args, latest, tag, w, seed, support):
    run = case(args, tag, w, seed)
    key = f"{w}-{seed}"
    manifest = json.loads((run / "manifest.json").read_text())
    assert manifest["settings"]["sections"] == METHODS[tag]
    index = json.loads((run.parent / "tasks/x5/index.json").read_text())
    selected = {k: r for k, r in index.items() if k.startswith(("transfer-", "shift-"))}
    assert len(selected) == 480
    fields = dict(method=METHODS[tag], run=key)
    rates = [r for r in support if r["run"] == key]
    names = {r["name"] for r in rates if r["name"] != "nil"}
    active = {r["name"] for r in rates if int(r["active"])}
    folder = run / "score/state"
    entries = {r["name"]: r for r in latest["table"](folder / "info/entries.tsv")}
    assert names <= entries.keys() and "nil" not in active
    assert active == {n for n in names if int(entries[n]["active"])}
    assert all(r["name"] == "nil" or (entries[r["name"]]["program"] == r["program"] and
               int(r["step"]) == int(entries[r["name"]]["step"])) for r in rates)
    jobs = latest["table"](folder / "info/jobs.tsv")
    def read(arm):
        records = {r["task"]: r for r in latest["table"](folder / arm / "tasks.tsv")}
        assert records.keys() == selected.keys()
        return records
    all_names = read("full")
    omissions = {name: read("omit-" + name) for name in active}
    called, lost, wrong = set(), set(), set()
    for k, item in all_names.items():
        uses = latest["names"](item["used"]) & active
        if uses and item["verdict"] == "checked":
            called.add(k)
            if any(omissions[n][k]["verdict"] != "checked" for n in uses):
                lost.add(k)
        if uses and item["verdict"] == "wrong":
            wrong.add(k)
    bill = int(jobs[-1]["total"])
    stats = dict(**fields, paid=bill, extraction=sum(int(r["cells"]) for r in jobs if r["kind"] == "abstract"),
                 eligible=len(rates), chosen=sum(int(r["selected"]) for r in rates),
                 entered=len(names), active=len(active), called=len(called), needed=len(lost), wrong=len(wrong))
    return stats, selected, all_names


def assess(args):
    prices, summary, comparisons = [], [], []
    latest = runpy.run_path(str(base(args, "same2", WORLDS[0]) / "gates/x5-summary.py"))
    aligned, reference, training = defaultdict(dict), {}, {}
    for tag, method in METHODS.items():
        records = list(section_prices(args, tag))
        prices.extend(records)
        for w, seed in product(WORLDS, SEEDS):
            key = (w[:-1], seed, method)
            stats, index, rows = details(args, latest, tag, w, seed, records)
            summary.append(stats)
            assert index == reference.setdefault("index", index)
            control = reference.setdefault((w, seed), rows)
            training.setdefault(key, 0)
            training[key] += stats["paid"]
            for task in sorted(rows):
                if index[task]["family"] == w[-1]:
                    assert task not in aligned[key]
                    aligned[key][task] = rows[task]
            comparisons.append(rr["score"](latest, control, rows, rows, method=method, mode=w[:-1],
                                            seed=seed, assignment=w[-1], training=stats["paid"]))
    for key, rows in aligned.items():
        kind, seed, method = key
        assert len(rows) == 480
        comparisons.append(rr["score"](latest, aligned[kind, seed, "off"], rows, rows,
                                        method=method, mode=kind, seed=seed, assignment="own", training=training[key]))
    args.out.mkdir(parents=True, exist_ok=True)
    for name, rows in (("prices", prices), ("sections", summary), ("intervention", comparisons)):
        file = name + ".tsv"
        save(args.out / file, rows)
        if args.compare:
            assert (args.out / file).read_bytes() == (args.compare / file).read_bytes(), file


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("root", type=Path)
    cli.add_argument("out", type=Path)
    cli.add_argument("--restored", action="store_true", help="Use folder layout from cycle-check.py")
    cli.add_argument("--compare", type=Path)
    assess(cli.parse_args())
