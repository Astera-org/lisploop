"""Verify the two single graph searches against the earlier retrieve run."""
import argparse
import csv
import runpy
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
study = runpy.run_path(str(HERE / "retrieve.py"))
read = study["read"]
symbols = study["symbols"]


def check_graph(folder):
    streaming, complete = (s.strip().splitlines()[1:] for s in
                           (folder / "weighted-graph.txt").read_text().split("Checking graph, streaming ")[1:])
    assert streaming == complete and len(streaming) == 14
    assert all("confirmed" in s for s in streaming if not s.startswith("Weighted"))
    assert sum(int(s.split(" defined, ")[1].split()[0]) for s in streaming if "queries" in s) == 1385


def verify(rows, original, arm):
    fields = ("id", "mode", "share", "items", "grammar", "index", "words", "cap", "lookup", "selected")
    for r, s in zip(rows, original, strict=True):
        assert all(r[k] == s[k] for k in fields)
        assert r["prefix"] == r["lookup"] and r["first"] == "absent"
        assert (int(r["prefix"]) + (int(r["grammar"]) if arm != "base" else 0)
                <= int(r["work"]) <= int(r["cap"]))
        assert r["last"] != "absent" and (r["last"] != "cutoff" or r["work"] == r["cap"])
        assert (r["last"] == "fit") == (r["checked"] != "0") == (r["program"] != "nil")
        if arm == "base":
            assert all(r[k] == s[k] for k in r if k != "cpu-us")


def analyze(folder, old):
    check_graph(folder)
    for panel in study["CORPORA"]:
        for model in study["MODELS"]:
            for bank in ("active", "roots"):
                for arm, scale in study["TREATMENTS"]:
                    label = f"{model}-{bank}-{panel}-{arm}-{scale}.tsv"
                    original = read(old / ("retrieve-" + label))
                    study["audit"](original, panel, arm, scale)
                    if arm == "base":
                        base = original
                    for choice in ["order", "weighted"]:
                        rows = read(folder / f"tariff-{choice}-{label}")
                        verify(rows, original, arm)
                        result = study["stats"](rows, base)
                        hits = sum(r["checked"] == "1" and symbols(r, "used") <= symbols(r, "selected")
                                   for r in rows)
                        yield [model, bank, panel, choice, arm, scale, *result[:6], hits,
                               *result[8:15], *result[16:]]


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("folder", type=Path)
    cli.add_argument("--reference", type=Path, default=HERE / "results/retrieve")
    args = cli.parse_args()
    out = csv.writer(sys.stdout, delimiter="\t", lineterminator="\n")
    out.writerow("model bank data schedule arm scale names trained index vocab before covered confined "
                 "checked wrong gain loss prior_both both lookup work judge cpu_us".split())
    out.writerows(analyze(args.folder, args.reference))
