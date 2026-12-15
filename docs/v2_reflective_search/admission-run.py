"""Factorial of nomination and argument learning. Run from v2 of probedCalls."""
from functools import partial
from pathlib import Path
import runpy

P = runpy.run_path(str(Path(__file__).with_name("integrated.py")))
CLOCK, ENDPOINTS, MARKS, WORK = (P[k] for k in ("CLOCK","ENDPOINTS","MARKS","WORK"))
SEEDS = (55103,58153)
BASE = [*P["BASE"],"--open-calls"]
PROBES = ["probe-unseen" if s=="general-first" else s for s in BASE]
VARIANTS = {"g":BASE,"p":PROBES,"a":[*BASE,"--infer-callbacks"],"b":[*PROBES,"--infer-callbacks"]}
arms = partial(P["arms"],variants=VARIANTS)
command = partial(P["command"],variants=VARIANTS)


if __name__=="__main__":
    P["execute"](__doc__,VARIANTS,SEEDS)
