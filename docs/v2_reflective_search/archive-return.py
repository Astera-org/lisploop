"""Compare alternative scopes of each fixed X5 learner on two workloads.

Rerun in an isolated directory. Material from the earlier export is used
only for native scoring. The scope experiments rebuild from saved ASTs.
"""
import argparse
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
import csv
from itertools import product
import lzma
from pathlib import Path
import subprocess

HERE = Path(__file__).resolve().parent
STATES = ("b1901-01", "b2919-01", "t1901-01", "t2919-01")
VIEWS = ("native", "cold", "archive", "prefix", "bare", "bank")
FAMILIES = {"x5": {"validation": 192, "transfer": 240, "shift": 240},
            "typed": {"typed": 137, "compose": 332}}
BUDGET = {"x5": 5000000, "typed": 2000000}
SESSIONS = [("solo", "cold"), *product(STATES, (v for v in VIEWS if v != "cold"))]


def run(opts, group, state, view):
    source = "-"
    if view == "native":
        source = opts.copies.resolve() / f"{state}.sexp"
    elif state != "solo":
        k, h = state.split("-")
        source = opts.initial.resolve() / k / f"h{h}.sexp"
    script = HERE / ("archive-return.lisp" if group == "x5" else "archive-typed.lisp")
    arguments = ("validation", "transfer", "shift") if group == "x5" else (
        opts.inputs.resolve() / "cases.sexp", opts.inputs.resolve() / "cross.sexp")
    parent = getattr(opts, group) / (state + "-" + view)
    with parent.with_suffix(".tsv").open("x") as f, parent.with_suffix(".log").open("x") as log:
        subprocess.run(["sbcl", "--dynamic-space-size", "7000", "--script", script, state, source, view,
                        str(BUDGET[group]), *arguments], stdout=f, stderr=log, cwd=opts.run, check=True)


def table(path, rows):
    opener = lzma.open if path.suffix == ".xz" else open
    with opener(path, "wt") as target:
        writer = csv.DictWriter(target, delimiter="\t", fieldnames=rows[0].keys(), lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)


def read(group, path, state, view):
    files = path / (state + "-" + view)
    rows = {}
    bill, meta = 0, {}
    with files.with_suffix(".tsv").open() as f:
        for row in csv.DictReader(f, delimiter="\t"):
            assert (row["view"], row["state"]) == (view, state) and None not in row
            i, verdict = row["task"], row["verdict"]
            assert i not in rows and verdict in ("checked", "miss", "wrong")
            assert (verdict == "miss") == (row["status"] != "solved")
            assert row["status"] != "unverified"
            if verdict != "miss":
                assert row["program"] != "nil"
            for k in ("search", "verify", "setup", "judge", "cpu-us", "size"):
                row[k] = int(row[k])
                assert row[k] >= 0
            assert row["search"] <= BUDGET[group] and bill <= row["setup"]
            bill = row["setup"]
            meta.setdefault(row["sig"], (bill, row["size"]))
            assert meta[row["sig"]] == (bill, row["size"])
            rows[i] = dict(**row, total=row["search"] + row["verify"], sample=i.split("-")[0])
    assert Counter(r["sample"] for r in rows.values()) == FAMILIES[group]
    labels = files.with_suffix(".log").read_text().splitlines()
    if view in ("cold", "native"):
        assert not labels
    else:
        assert len(labels) == len(meta)
        for line in labels:
            role, sig, p, names = line.split("\t")
            assert role == "view" and meta[sig] == (int(p), len(names.split(",")) if names else 0)
    return rows, labels


def subsets(group, rows):
    for sample in FAMILIES[group]:
        yield sample, [i for i, r in rows.items() if r["sample"] == sample]
    if group == "x5":
        yield "x5-test", [i for i, r in rows.items() if r["sample"] != "validation"]


def counts(rows, ids):
    done = [rows[i] for i in ids if rows[i]["verdict"] == "checked"]
    return dict(n=len(ids), checked=len(done), wrong=sum(rows[i]["verdict"] == "wrong" for i in ids),
                higher=sum("(specialized_" in r["program"] for r in done),
                promoted=sum("(element_" in r["program"] for r in done),
                ground=sum("(disc" in r["program"] for r in done),
                **{k: sum(rows[i][k] for i in ids) for k in ("search", "verify", "total", "judge", "cpu-us")})


def pair(a, b, ids):
    def gain(x, y, label):
        return [i for i in ids if y[i]["verdict"] == label and x[i]["verdict"] != label]
    plus, minus = gain(a, b, "checked"), gain(b, a, "checked")
    common = [i for i in ids if a[i]["verdict"] == b[i]["verdict"] == "checked"]
    return dict(gains=len(plus), losses=len(minus), new_wrong=len(gain(a, b, "wrong")),
                gone_wrong=len(gain(b, a, "wrong")), common=len(common),
                old_common=sum(a[i]["search"] for i in common), new_common=sum(b[i]["search"] for i in common),
                saved=sum(a[i]["total"] - b[i]["total"] for i in ids),
                changed=",".join(sorted(plus + minus)))


def summarize(opts):
    records, prices, contrasts, traces, costs = [], [], [], [], []
    for group in FAMILIES:
        panels = {}
        for state, view in SESSIONS:
            rows, lines = read(group, getattr(opts, group), state, view)
            assert not panels or next(iter(panels.values())).keys() == rows.keys()
            panels[state, view] = rows
            for i in sorted(rows):
                records.append(rows[i])
            traces.extend(f"{group}\t{state}\t{view}\t" + line for line in lines)
            costs.append(dict(state=state, view=view, panel=group, signatures=len({r["sig"] for r in rows.values()}),
                              activation=max(r["setup"] for r in rows.values())))
            for set_name, ids in subsets(group, rows):
                prices.append(dict(state=state, view=view, panel=set_name, **counts(rows, ids)))
        for state in STATES:
            for first, second in product(VIEWS, VIEWS):
                if first == second:
                    continue
                a = panels["solo" if first == "cold" else state, first]
                b = panels["solo" if second == "cold" else state, second]
                assert all(a[k]["sig"] == b[k]["sig"] for k in a)
                for name, ids in subsets(group, a):
                    contrasts.append(dict(state=state, panel=name, before=first, after=second, **pair(a, b, ids)))
    assert len(records) == len(SESSIONS) * sum(sum(values.values()) for values in FAMILIES.values())
    opts.out.mkdir(parents=True, exist_ok=True)
    for name, data in (("summary.tsv", prices), ("setup.tsv", costs), ("pairs.tsv.xz", contrasts),
                       ("decisions.tsv.xz", records)):
        table(opts.out / name, data)
    (opts.out / "views.txt.xz").write_bytes(lzma.compress(("\n".join(traces) + "\n").encode()))
    if opts.compare:
        for name in ("pairs.tsv.xz", "setup.tsv", "views.txt.xz"):
            assert (opts.out / name).read_bytes() == (opts.compare / name).read_bytes(), name
        for name in ("summary.tsv", "decisions.tsv.xz"):
            def core(path):
                with (lzma.open(path, "rt") if name.endswith(".xz") else path.open()) as f:
                    return [{k: v for k, v in row.items() if k != "cpu-us"}
                            for row in csv.DictReader(f, delimiter="\t")]
            assert core(opts.out / name) == core(opts.compare / name), name
    print(len(records), "decisions in", len(prices), "comparisons by view and panel")


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    for name in ("x5", "typed", "out"):
        p.add_argument(name, type=Path)
    p.add_argument("--run", type=Path, help="history2/v2")
    p.add_argument("--copies", type=Path, help="scoring-copies directory from history.py")
    p.add_argument("--initial", type=Path, help="original X5 results")
    p.add_argument("--inputs", type=Path, help="directory of cases.sexp and cross.sexp")
    p.add_argument("--jobs", type=int, default=1)
    p.add_argument("--compare", type=Path)
    args = p.parse_args()
    if args.run:
        args.x5.mkdir(parents=True)
        args.typed.mkdir(parents=True)
        with ThreadPoolExecutor(max_workers=args.jobs) as executor:
            futures = [executor.submit(run, args, g, s, v) for g in FAMILIES for s, v in SESSIONS]
            for future in futures:
                future.result()
    summarize(args)
