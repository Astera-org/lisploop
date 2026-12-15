"""Compare four forms of within-task evidence over the same finite teachers."""
from argparse import ArgumentParser
from pathlib import Path
import runpy

D = Path(__file__).resolve().parent
lift = runpy.run_path(str(D / "lift-run.py"))
ARMS = ("cold", "full", "branch")
MODES = ("fresh", "traces", "levels", "graph")
METHODS = [a+"-"+m for a in ARMS for m in MODES]


if __name__ == "__main__":
    p = ArgumentParser(description=__doc__)
    p.add_argument("output", type=Path)
    for key in ("tree", "samples", "library"):
        p.add_argument("--"+key, type=lambda x: Path(x).resolve(), required=True)
    p.add_argument("--jobs", type=int, default=3)
    p.add_argument("--shards", type=int, default=2)
    args = p.parse_args()
    args.budget, args.script, args.methods = 5000000, "retained-questions.lisp", METHODS
    lift["run"](args)
