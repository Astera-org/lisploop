"""Measure the contribution of composed data arguments. Use the same judge as the type trials."""
from pathlib import Path
import argparse
import json
import lzma
import os
import re
import runpy
import subprocess

HERE = Path(__file__).resolve().parent
t = runpy.run_path(str(HERE / "scheme-summary.py"))
SEEDS = ("1901", "2919")
TRY = ("direct", "columns", "defer")


def plan(a):
    if a.reference is None and not a.against:
        yield "cold", "plain", "solo"
        yield "wider", "plain", "solo"
        for seed in SEEDS:
            yield "wider", "base", seed
    for policy in a.policy:
        for seed in SEEDS:
            yield "wider", policy, seed


def label(key):
    mode, policy, ground = key
    return mode, policy if ground == "solo" else policy + "-2", ground


def run_trial(a, key):
    mode, policy, ground = key
    cmd = ["sbcl", "--dynamic-space-size", "7000", "--script", str(HERE / a.script),
           str(a.base.with_suffix(".sexp")), mode, "-"]
    env = os.environ.copy()
    env.pop("SUPPLY", None)
    if ground != "solo":
        cmd.extend([str(a.initial.resolve() / f"b{ground}" / "h01.sexp"), "both", "2"])
        if policy != "base":
            env["SUPPLY"] = policy
    dst = t["prefix"](a.base, label(key))
    with dst.with_suffix(".tsv").open("w") as out, dst.with_suffix(".log").open("w") as log:
        subprocess.run(cmd, cwd=a.run, env=env, stdout=out, stderr=log, check=True)


def read_existing(ref, panels, n):
    rows = t["comparable"](ref)
    for seed in SEEDS:
        selected = [r for r in rows if r["ground"] == seed and r["control"] == "both-2"]
        key = "wider", "base", seed
        panels[key] = {int(r["id"]): {**r, "control": "base", "checked": r["checked"] == "True",
                                      "wrong": r["wrong"] == "True", "total": int(r["total"])} for r in selected}
        assert len(panels[key]) == n


def details(key, group, rows):
    # G names in auxiliary slots of the lambda body are a separate use.
    result = t["totals"](key, group, rows)
    joined = [r for r in rows if r["checked"] and t["higher"](r)]
    explicit = [r for r in joined if re.search(r"\(g\d+ x\d+\)", r["program"])]
    result["composed"] = len(explicit)
    result["inner"] = sum(bool(re.search(r"\(g\d+ v\d+\)", r["program"])) for r in joined)
    return result


def measure(a):
    a.base = a.base.resolve()
    meta = {m["id"]: {k: v for k, v in m.items() if k != "id"}
            for m in json.loads(a.base.with_suffix(".json").read_text())}
    panels, changes, summary, rows, setup, counts = {}, [], [], [], [], []
    if a.reference:
        read_existing(a.reference, panels, len(meta))
    if a.against:
        previous = t["comparable"](a.against)
        for r in previous:
            key = r["mode"], r["control"], r["ground"]
            panel = panels.setdefault(key, {})
            i = int(r["id"])
            assert i not in panel and all(r[k] == val for k, val in meta[i].items())
            panel[i] = {**r, "checked": r["checked"] == "True", "wrong": r["wrong"] == "True",
                        "total": int(r["total"])}
        assert all(len(v) == len(meta) for v in panels.values())
    for key in plan(a):
        assert key not in panels
        if a.run:
            run_trial(a, key)
        mode, policy, ground = key
        st = None if a.no_stats else {}
        d, lines = t["read_panel"](a.base, (mode, "plain", ground), meta, label(key), st)
        for r in d.values():
            r["control"] = policy
        if st:
            counts.append(dict(mode=mode, control=policy, ground=ground, **st))
        setup.extend("\t".join((policy, s)) for s in lines)
        panels[key] = d
        group = [d[i] for i in sorted(d)]
        rows.extend(group)
        summary.append(details(key, "all", group))
        for name in sorted({r["group"] for r in group}):
            summary.append(details(key, name, [r for r in group if r["group"] == name]))
    for key in plan(a):
        for before in panels:
            if before == key:
                break
            if before[-1] == key[-1] or before[-1] == "solo":
                changes.append(t["pairs"](panels, key, before))
    a.out.mkdir(exist_ok=True, parents=True)
    t["table"](a.out / "paired.tsv", changes)
    t["table"](a.out / "rows.tsv.xz", rows)
    t["table"](a.out / "summary.tsv", summary)
    if counts:
        t["table"](a.out / "counts.tsv", counts)
    (a.out / "setup.txt.xz").write_bytes(lzma.compress(("\n".join(setup) + "\n").encode()))
    if a.compare:
        assert t["comparable"](a.out) == t["comparable"](a.compare)
        for name in ["paired.tsv", "setup.txt.xz"] + (["counts.tsv"] if counts else []):
            assert (a.out / name).read_bytes() == (a.compare / name).read_bytes()


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("base", type=Path)
    p.add_argument("out", type=Path)
    p.add_argument("--reference", type=Path, help="previous 137-case placement results")
    p.add_argument("--against", type=Path, help="compare to previously measured controls")
    p.add_argument("--run", type=Path, help="pinned v2 directory")
    p.add_argument("--initial", type=Path, help="directory containing X5 run directories")
    p.add_argument("--script", default="scheme-kernel.lisp")
    p.add_argument("--policy", nargs="+", default=TRY)
    p.add_argument("--no-stats", action="store_true")
    p.add_argument("--compare", type=Path)
    measure(p.parse_args())
