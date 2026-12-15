"""Replay root and projected banks with the same learned higher-order scope."""
from pathlib import Path
import argparse
import json
import lzma
import runpy
import subprocess

HERE = Path(__file__).resolve().parent
t = runpy.run_path(str(HERE / "scheme-summary.py"))


def run_arm(base, script, kernel, initial, site, size, seed, dst):
    args = ["sbcl", "--dynamic-space-size", "7000", "--script", str(HERE / script),
            str(base.with_suffix(".sexp")), "wider", "-", str(initial / f"b{seed}" / "h01.sexp"), site, size]
    with dst.with_suffix(".tsv").open("w") as out, dst.with_suffix(".log").open("w") as log:
        subprocess.run(args, cwd=kernel, stdout=out, stderr=log, check=True)


def summarize(a):
    base = a.base.resolve()
    meta = {m["id"]: {k: v for k, v in m.items() if k != "id"}
            for m in json.loads(base.with_suffix(".json").read_text())}
    assert len(meta) == 137
    baseline = t["comparable"](a.reference)
    panels, changes, results, rows, setup = {}, [], [], [], []
    for ground in t["GROUND"]:
        key = "wider", "plain", ground
        selected = [r for r in baseline if (r["mode"], r["control"], r["ground"]) == key]
        panels[key] = {int(r["id"]): {**r, "checked": r["checked"] == "True", "wrong": r["wrong"] == "True",
                                      "total": int(r["total"])} for r in selected}
        assert len(panels[key]) == len(meta)
    for size in ("2", "3", "full"):
        for site in ("root", "projected", "both"):
            for ground in t["GROUND"][1:]:
                label = "wider", f"{site}-{size}", ground
                if a.run:
                    run_arm(base, a.script, a.run.resolve(), a.initial.resolve(), site, size, ground,
                            t["prefix"](base, label))
                arm = "wider", "plain", ground
                d, lines = t["read_panel"](base, arm, meta, label)
                for r in d.values():
                    r["control"] = label[1]
                setup.extend("\t".join((label[1], s)) for s in lines)
                panels[label] = d
                for ref in (("wider", "plain", "solo"), arm):
                    changes.append(t["pairs"](panels, label, ref))
                if site == "both":
                    changes.append(t["pairs"](panels, label, ("wider", f"root-{size}", ground)))
                group = [d[i] for i in sorted(d)]
                rows.extend(group)
                results.append(t["totals"](label, "all", group))
    a.out.mkdir(exist_ok=True, parents=True)
    t["table"](a.out / "paired.tsv", changes)
    t["table"](a.out / "rows.tsv.xz", rows)
    t["table"](a.out / "summary.tsv", results)
    (a.out / "setup.txt.xz").write_bytes(lzma.compress(("\n".join(setup) + "\n").encode()))
    if a.compare:
        assert t["comparable"](a.out) == t["comparable"](a.compare)
        for name in ("paired.tsv", "setup.txt.xz"):
            assert (a.out / name).read_bytes() == (a.compare / name).read_bytes()


if __name__ == "__main__":
    cli = argparse.ArgumentParser()
    cli.add_argument("base", type=Path)
    cli.add_argument("reference", type=Path)
    cli.add_argument("out", type=Path)
    cli.add_argument("--run", type=Path)
    cli.add_argument("--initial", type=Path)
    cli.add_argument("--script", choices=("scheme-run.lisp", "scheme-kernel.lisp"), default="scheme-run.lisp")
    cli.add_argument("--compare", type=Path)
    summarize(cli.parse_args())
