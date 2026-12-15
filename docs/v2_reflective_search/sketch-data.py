"""Rebuild the sketch learner's examples using previous checked search results."""
from argparse import ArgumentParser
from pathlib import Path
import csv
import re
import runpy
import subprocess
import sys

D = Path(__file__).resolve().parent
data = runpy.run_path(str(D / "selection.py"))
sample = data["T"] / "typed"


def training(panel, source, out):
    totals = dict(tasks=0, solved=0, misses=0, wrong=0, paid=0, judge=0)
    programs = {}
    for file in sorted((sample / panel / "trials").glob("*.tsv")):
        for visit in data["read"](file):
            if visit["method"] != "select":
                continue
            k = (int(visit["i"]), visit["suite"])
            assert k not in programs
            checked = visit["verdict"] == "sound"
            totals["tasks"] += 1
            totals["paid"] += int(visit["paid"])
            totals["judge"] += int(visit["judge"])
            totals["solved" if checked else "wrong" if visit["verdict"] == "impostor" else "misses"] += 1
            if checked:
                assert visit["near"] == visit["far"] == "96"
                programs[k] = visit["program"]
            else:
                programs[k] = None
    with (out / (panel + "-teachers.sexp")).open("x") as f:
        for line in source.read_text().splitlines():
            m = re.match(r"^\(:id (\d+) :(?:kind|case) :(\w+) ", line)
            assert m
            program = programs.pop((int(m[1]), m[2]))
            if program:
                # These checks belong to the training pool. The learner
                # receives actual programs and examples, no target AST.
                fields = line[line.index(":rows "):].strip()
                print(f"(:solution {program} :{line.split()[2][1:]} :{m[2]} {fields}", file=f)
    assert not programs
    return dict(panel=panel, **totals)


def prepare(out):
    out.mkdir(parents=True)
    counts = []
    for panel, (generator, _, _) in data["panels"].items():
        path = out / (panel + ".sexp")
        subprocess.run([sys.executable, "-I", D / (generator + ".py"), path], check=True)
        counts.append(training(panel, path, out))
    with (out / "cost.tsv").open("x") as f:
        w = csv.DictWriter(f, delimiter="\t", fieldnames=list(counts[0]), lineterminator="\n")
        w.writeheader()
        w.writerows(counts)


if __name__ == "__main__":
    p = ArgumentParser(description=__doc__)
    p.add_argument("out", type=Path)
    prepare(p.parse_args().out)
