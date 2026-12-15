"""Check complete, matched panels. Costs in cells include setup.

COMPARABLE pulls up every difference, including in charges and programs,
while omitting the CPU clock. Never replace a failed row with a miss.
"""

from collections import Counter
from itertools import product
from pathlib import Path
import argparse
import csv
import lzma
import re
import subprocess

HERE = Path(__file__).resolve().parent
ARMS = "cold", "selected", "wider", "all"
GROUND = "solo", "1901", "2919"
QUESTIONS = "single", "sequential", "counterexample", "batch"


def design():
    yield from product(ARMS, ("plain",), GROUND)
    yield from product(ARMS[:3], QUESTIONS, ("solo",))


def prefix(base, arm):
    return base.parent / (base.name + "-" + "-".join(arm))


def run(kernel, base, initial, script):
    for mode, question, ground in design():
        dest = prefix(base, (mode, question, ground))
        args = ["sbcl", "--dynamic-space-size", "7000", "--script", str(HERE / script),
                str(base.with_suffix(".sexp")), mode, "-" if question == "plain" else question]
        if ground != "solo":
            args.append(str(initial / f"b{ground}" / "h01.sexp"))
        with dest.with_suffix(".tsv").open("w") as out, dest.with_suffix(".log").open("w") as log:
            subprocess.run(args, cwd=kernel, stdout=out, stderr=log, check=True)


def read_panel(base, arm, meta, label=None, stats=None):
    path = prefix(base, label or arm)
    with path.with_suffix(".tsv").open() as f:
        rows = list(csv.DictReader(f, delimiter="\t"))
    mode, q, ground = arm
    assert len(meta) == len(rows)
    data = {}
    for row in rows:
        i = int(row["id"])
        assert i not in data and i in meta
        assert row["mode"] == mode and row["oracle"] == ("nil" if q == "plain" else q)
        checks = tuple(map(int, (row["ordinary"], row["longer"])))
        accepted = row["status"] == ("solved" if q == "plain" else "consistent")
        assert all(abs(v) == int(accepted) for v in checks)
        assert not accepted or row["program"] != "nil"
        if q != "plain":
            assert int(row["charged"]) <= 2000000 and int(row["extra"]) < 8
        data[i] = dict(**row, **meta[i], ground=ground, control=q, checked=checks == (1, 1),
                       wrong=-1 in checks, total=int(row["charged"]) + int(row["setup"]))
    lines = path.with_suffix(".log").read_text().splitlines()
    if stats is not None:
        keys = ("proposed", "opened", "evaluations", "hits", "indirect", "direct")
        tag, *items = lines.pop().split("\t")
        assert tag == "supply" and len(items) == len(keys)
        stats.update(zip(keys, map(int, items)))
    assert lines[0].startswith("acquisition\t") and len(lines) == 1 + len({(m["input"], m["output"]) for m in meta.values()})
    assert sum(int(s.split("\t")[2]) for s in lines[1:]) == sum(int(r["setup"]) for r in rows)
    return data, ["\t".join((*arm, line)) for line in lines]


def higher(r):
    return "hof_" in r["program"] or "specialized_" in r["program"]


def totals(arm, group, rows):
    mode, q, ground = arm
    done = [r for r in rows if r["checked"]]
    return dict(mode=mode, control=q, ground=ground, group=group, n=len(rows),
                checked=len(done), wrong=sum(r["wrong"] for r in rows),
                ordinary=sum(r["ordinary"] == "1" for r in rows),
                longer=sum(r["longer"] == "1" for r in rows),
                higher=sum(higher(r) for r in done),
                both=sum(higher(r) and bool(re.search(r"\(g[0-9]+ ", r["program"])) for r in done),
                **{k: sum(int(r[k]) for r in rows)
                   for k in ("setup", "charged", "total", "judge", "cpu-us", "rounds", "extra", "query")})


def pairs(data, arm, before):
    a, b = data[before], data[arm]
    assert a.keys() == b.keys()
    common = [i for i in a if a[i]["checked"] and b[i]["checked"]]

    def gains(label):
        return sum(b[i][label] and not a[i][label] for i in a)

    def losses(label):
        return sum(a[i][label] and not b[i][label] for i in a)

    def search(d):
        return sum(int(d[i]["charged"]) for i in common)

    return dict(before="-".join(before), after="-".join(arm), gains=gains("checked"), losses=losses("checked"),
                new_wrong=gains("wrong"), removed_wrong=losses("wrong"), common=len(common),
                old_common=search(a), new_common=search(b),
                saved=sum(a[i]["total"] - b[i]["total"] for i in a),
                changed=",".join(str(i) for i in sorted(a)
                                 if (a[i]["checked"], a[i]["wrong"]) != (b[i]["checked"], b[i]["wrong"])))


def contrasts(data):
    for arm in design():
        mode, q, ground = arm
        if mode != "cold":
            yield pairs(data, arm, ("cold", q, ground))
        if mode in ("wider", "all"):
            yield pairs(data, arm, (ARMS[ARMS.index(mode)-1], q, ground))
        if ground != "solo":
            yield pairs(data, arm, (mode, q, "solo"))
        if q in QUESTIONS[1:]:
            yield pairs(data, arm, (mode, "single", ground))
    for mode, ground in product(ARMS[1:], GROUND[1:]):
        yield pairs(data, (mode, "plain", ground), ("cold", "plain", "solo"))


def table(path, rows):
    stream = lzma.open(path, "wt") if path.suffix == ".xz" else path.open("w")
    with stream:
        writer = csv.DictWriter(stream, fieldnames=list(rows[0]), delimiter="\t", lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)


def summarize(base, out):
    import json
    raw = json.loads(base.with_suffix(".json").read_text())
    meta = {m["id"]: {k: v for k, v in m.items() if k != "id"} for m in raw}
    assert len(raw) == len(meta) == 137
    groups = Counter(m["group"] for m in raw)
    out.mkdir(exist_ok=True, parents=True)
    panels, results, trace, setup = {}, [], [], []
    for arm in design():
        d, log = read_panel(base, arm, meta)
        panels[arm] = d
        setup.extend(log)
        rows = [d[i] for i in sorted(d)]
        trace.extend(rows)
        results.append(totals(arm, "all", rows))
        for g in sorted(groups):
            results.append(totals(arm, g, [r for r in rows if r["group"] == g]))
    table(out / "paired.tsv", list(contrasts(panels)))
    table(out / "summary.tsv", results)
    table(out / "rows.tsv.xz", trace)
    (out / "setup.txt.xz").write_bytes(lzma.compress(("\n".join(setup) + "\n").encode()))


def comparable(path):
    with lzma.open(path / "rows.tsv.xz", "rt") as f:
        return [{k: v for k, v in row.items() if k != "cpu-us"} for row in csv.DictReader(f, delimiter="\t")]


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("base", type=Path)
    p.add_argument("out", type=Path)
    p.add_argument("--run", type=Path, metavar="KERNEL")
    p.add_argument("--script", choices=["scheme-run.lisp", "scheme-kernel.lisp"], default="scheme-run.lisp")
    p.add_argument("--initial", type=Path, metavar="X5_RESULTS")
    p.add_argument("--compare", type=Path)
    args = p.parse_args()
    if args.run:
        run(args.run.resolve(), args.base.resolve(), args.initial.resolve(), args.script)
    summarize(args.base, args.out)
    if args.compare:
        assert comparable(args.out) == comparable(args.compare)
        for name in ("paired.tsv", "setup.txt.xz"):
            assert (args.out / name).read_bytes() == (args.compare / name).read_bytes()
        print("All programs, decisions, charges and contrasts match.")
