"""Report retained evidence inside each graph, with proposal sequence checks."""
import argparse
import csv
from pathlib import Path
import runpy
import sys

HERE = Path(__file__).resolve().parent
study = runpy.run_path(str(HERE / "retrieve.py"))
read = study["read"]
ARMS = ("base", "root", "keep", "apply", "root-keep", "root-keep-apply")


def same(a, b):
    return all(a[k] == b[k] for k in ["program", "checked", "judge"])


def aggregate(panel, bank, model, arm, base, rows):
    for r, s in zip(rows, base, strict=True):
        assert all(r[k] == s[k] for k in ["id", "grammar", "cap"])
        assert 0 <= int(r["work"]) <= 1_250_000
        assert (r["status"] == "fit") == (r["checked"] != "0") == (r["program"] != "nil")
        if r["status"] == "cutoff":
            assert r["work"] == r["cap"]
        assert int(r["hits"]) + int(r["misses"]) <= int(r["calls"])
        if "apply" not in arm:
            assert r["hits"] == r["misses"] == "0"
        if s["status"] in ("fit", "miss") and r["status"] in ("fit", "miss"):
            assert same(r, s)
            assert r["rows"] == s["rows"]
            assert r["status"] == s["status"]
        if arm == "root":
            assert int(r["links"]) <= int(s["links"])
        if arm == "keep":
            assert int(r["work"]) <= int(s["work"])
    success = [(s, r) for s, r in zip(base, rows) if r["checked"] == s["checked"] == "1"]
    common = len(success)
    hits = sum(r["checked"] == "1" for r in rows)
    return [model, bank, panel, arm, hits, sum(r["checked"] == "-1" for r in rows),
            hits - common, sum(r["checked"] == "1" for r in base) - common,
            sum(r["status"] == "memory" for r in rows),
            sum(int(s["work"]) for s, _ in success), sum(int(r["work"]) for _, r in success),
            *(sum(int(r[k]) for r in rows) for k in
              ("links", "visits", "calls", "split", "hits", "misses", "work", "judge", "cpu-us"))]


def analyze(folder):
    for arm in ARMS:
        assert (folder / f"retain-{arm}.txt").read_bytes() == (HERE / "results/tariff/weighted-graph.txt").read_bytes()
    for panel in study["CORPORA"]:
        for model in study["MODELS"]:
            for bank in ("active", "roots"):
                stem = f"{model}-{bank}-{panel}"
                for arm in ARMS:
                    rows = read(folder / f"retain-{stem}-{arm}.tsv")
                    if arm == "base":
                        base = rows
                        prior = read(HERE / f"results/retrieve/retrieve-{stem}-base-1.tsv")
                        study["audit"](prior, panel, "base", 1)
                        for r, s in zip(rows, prior, strict=True):
                            assert same(r, s) and r["work"] == s["work"] and r["status"] == s["last"]
                    yield aggregate(panel, bank, model, arm, base, rows)


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("folder", type=Path)
    o = cli.parse_args()
    out = csv.writer(sys.stdout, delimiter="\t", lineterminator="\n")
    out.writerow("model bank panel arm checked wrong gain loss memory prior_both both links visits calls "
                 "split hits misses work judge cpu_us".split())
    out.writerows(analyze(o.folder))
