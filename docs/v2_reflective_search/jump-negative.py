"""Negative control in a private tree. Can skipping the price check lose a solution?"""
import csv
from pathlib import Path
from shutil import copytree
import subprocess
import sys
from tempfile import TemporaryDirectory

D = Path(__file__).resolve().parent
remove = "(and independent (= (demand-fork-cheapest fork) (derivations-cost (nth i nodes))))"

with TemporaryDirectory() as folder:
    tree = Path(folder) / "trial"
    copytree(Path(sys.argv[1]) / "v2", tree)
    source = tree / "demand.lisp"
    text = source.read_text()
    assert text.count(remove) == 1
    source.write_text(text.replace(remove, "independent"))
    data = subprocess.check_output(["sbcl", "--script", D / "jump-scale.lisp", "negative"], cwd=tree, text=True)

trials = list(csv.DictReader(data.splitlines(), delimiter="\t"))
assert len(trials) == 12 and all(r["status"] == "fit" for r in trials if "jump" not in r["method"])
print(data, end="")
assert any(r["status"] == "miss" for r in trials if "jump" in r["method"])
