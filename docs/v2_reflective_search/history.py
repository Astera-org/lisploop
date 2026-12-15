"""Read-only transfer from actual X5 states. No second recovery run."""
from itertools import product
from pathlib import Path
import argparse
import json
import lzma
import re
import runpy
import subprocess

HERE = Path(__file__).resolve().parent
t = runpy.run_path(str(HERE / "scheme-summary.py"))
ORDERS = "b1901", "b2919", "t1901", "t2919"
HOURS = "01", "10"
KEYS = [f"{k}-{h}" for k, h in product(ORDERS, HOURS)]
MODES = ("native", "active", "archive", "catalog", "prefix", "thin")
PRICES = ("joint", "broad", "joint80", "broad80")


def checkpoint(a, key):
    k, h = key.split("-")
    return a.initial.resolve() / k / f"h{h}.sexp"


def prepare(a):
    files, names = [], []
    a.export.mkdir(parents=True)
    for key in KEYS:
        files.extend([key, str(checkpoint(a, key))])
        names.extend([key, str(checkpoint(a, key)), str(a.export / f"{key}.sexp")])
    for kernel, script, args, out in ((a.kernel4, "archive-options", files, "options"),
                                     (a.old, "history-export", names, "export")):
        with (a.export / (out + ".tsv")).open("w") as out_file:
            subprocess.run(["sbcl", "--dynamic-space-size", "8000", "--script",
                            str(HERE / (script + ".lisp")), *args], cwd=kernel, stdout=out_file, check=True)


def run(a, key, mode):
    old = mode == "original"
    role = "native" if old else mode
    file = (a.export / f"{key}.sexp") if mode == "native" else checkpoint(a, key)
    base = t["prefix"](a.locations[mode], (role, "plain", key))
    base.parent.mkdir(exist_ok=True, parents=True)
    with base.with_suffix(".tsv").open("w") as out, base.with_suffix(".log").open("w") as err:
        subprocess.run(["sbcl", "--dynamic-space-size", "8000", "--script", str(HERE / "history.lisp"),
                        key, str(file), role, str(a.base.with_suffix(".sexp"))],
                       cwd=a.old if old else a.run, stdout=out, stderr=err, check=True)


def external(path, panels, meta, mode, name):
    for r in t["comparable"](path):
        if r["mode"] != mode:
            continue
        arm = (name, "plain", r["ground"])
        d = panels.setdefault(arm, {})
        i = int(r["id"])
        assert i not in d and all(r[k] == v for k, v in meta[i].items())
        d[i] = {**r, "checked": r["checked"] == "True", "wrong": r["wrong"] == "True",
                "total": int(r["total"])}


def contrasts(panels):
    for key in KEYS:
        for mode in MODES:
            trial = mode, "plain", key
            yield t["pairs"](panels, trial, ("cold", "plain", "solo"))
            if mode != "native":
                yield t["pairs"](panels, trial, ("native", "plain", key))
            if key.endswith("-10"):
                yield t["pairs"](panels, trial, (mode, "plain", key[:6] + "01"))
        for x, y in (("original", "native"), ("active", "archive"), ("active", "thin"),
                     ("thin", "catalog"), ("archive", "catalog"), ("catalog", "prefix")):
            yield t["pairs"](panels, (y, "plain", key), (x, "plain", key))
        if key[0] == "b":
            yield t["pairs"](panels, ("catalog", "plain", key), ("second", "plain", key[1:5]))


def price_contrasts(panels):
    for key in KEYS:
        for mode in PRICES:
            baseline = "prefix" if mode.endswith("80") else "catalog"
            arm = mode, "plain", key
            for other in (baseline, "archive", "native"):
                yield t["pairs"](panels, arm, (other, "plain", key))
            if mode.startswith("broad"):
                yield t["pairs"](panels, arm, (mode.replace("broad", "joint"), "plain", key))
            yield t["pairs"](panels, arm, ("cold", "plain", "solo"))


def aggregate(a):
    raw = json.loads(a.base.with_suffix(".json").read_text())
    meta = {m["id"]: {k: v for k, v in m.items() if k != "id"} for m in raw}
    assert len(meta) == 332
    results, trace, activations, panels = [], [], [], {}
    external(a.cold, panels, meta, "cold", "cold")
    external(a.second, panels, meta, "wider", "second")
    if a.joint:
        for mode in ("prefix", "catalog", "archive", "native"):
            external(a.joint, panels, meta, mode, mode)
    for key, mode in product(KEYS, PRICES if a.joint else ("original", *MODES)):
        if a.run:
            run(a, key, mode)
        role = "native" if mode == "original" else mode
        d, log = t["read_panel"](a.locations[mode], (role, "plain", key), meta)
        for r in d.values():
            r["mode"] = mode
        arm = mode, "plain", key
        panels[arm] = d
        rows = [d[i] for i in sorted(d)]
        trace.extend(rows)
        labels = log[0].split("\t")
        assert labels[3::2] == ["acquisition", "higher", "roots", "prepare"]
        acquisition, higher, roots, cpu = map(int, labels[4::2])
        activations.extend([mode + "\t" + log[0].rsplit("\t", 2)[0]] +
                           [mode + "\t" + s for s in log[1:]])
        total = t["totals"](arm, "all", rows)
        uses = [r["program"] for r in rows if r["checked"] and "(specialized_" in r["program"]]
        total.update(offers=higher, candidates=roots, activation=acquisition,
                     cost=total["total"] + acquisition, prepare_us=cpu,
                     joint=sum("(element_" in tm for tm in uses),
                     supplied=sum(bool(re.search(r"\(element_\d+ x\d+\)", tm)) for tm in uses))
        del total["both"]  # G numbers belong to the prototype. Here the names start with ELEMENT_.
        results.append(total)
    a.out.mkdir(exist_ok=True, parents=True)
    compare = price_contrasts if a.joint else contrasts
    t["table"](a.out / "paired.tsv", list(compare(panels)))
    t["table"](a.out / "summary.tsv", results)
    t["table"](a.out / "rows.tsv.xz", trace)
    (a.out / "setup.txt.xz").write_bytes(lzma.compress(("\n".join(activations) + "\n").encode()))
    if a.compare:
        assert t["comparable"](a.out) == t["comparable"](a.compare)
        names = ["paired.tsv", "setup.txt.xz"]
        if not a.joint:
            names.extend(["options.tsv", "export.tsv"])
        for name in names:
            assert (a.out / name).read_bytes() == (a.compare / name).read_bytes(), name


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("base", type=Path)
    p.add_argument("out", type=Path)
    p.add_argument("--native", type=Path)
    p.add_argument("--original", type=Path)
    p.add_argument("--cold", type=Path, default=HERE / "results/composed1")
    p.add_argument("--second", type=Path, default=HERE / "results/composed3")
    p.add_argument("--run", type=Path, help="restored history1/v2")
    p.add_argument("--old", type=Path, help="restored x5/v2")
    p.add_argument("--kernel4", type=Path, help="restored inputs4/v2")
    p.add_argument("--initial", type=Path, help="X5 results with the eight original checkpoints")
    p.add_argument("--compare", type=Path)
    p.add_argument("--joint", type=Path, help="measure joint pricing, use earlier checkpoint controls here")
    args = p.parse_args()
    args.base = args.base.resolve()
    args.locations = dict.fromkeys(PRICES if args.joint else MODES, args.base)
    args.locations["native"] = args.native or args.base.parent / "native/cases"
    args.locations["original"] = args.original or args.base.parent / "original/cases"
    if args.run and not args.joint:
        args.export = args.base.parent / "scoring-copies"
        prepare(args)
        args.out.mkdir(parents=True, exist_ok=True)
        for name in ("options.tsv", "export.tsv"):
            (args.out / name).write_bytes((args.export / name).read_bytes())
    aggregate(args)
