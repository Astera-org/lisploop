"""X5 on new tasks with general function experiments and necessary observations."""
from functools import partial
from pathlib import Path
import runpy

P = runpy.run_path(str(Path(__file__).with_name("integrated.py")))
CLOCK, ENDPOINTS, MARKS, WORK = (P[k] for k in ("CLOCK", "ENDPOINTS", "MARKS", "WORK"))
SEEDS = (63587, 64231)
BASE = ["probe-unseen" if s == "general-first" else s for s in P["BASE"]]
BASE += ["--infer-callbacks", "--open-calls"]
REQUIRE = ["--required-answers", "first"]
NOMINATE = ["--nominate-contexts"]
VARIANTS = {
    "d": BASE,
    "r": [*BASE, *REQUIRE],
    "c": [*BASE, *NOMINATE],
    "b": [*BASE, *REQUIRE, *NOMINATE],
}


def arms(variant, checkpoint, scorer, variants=VARIANTS):
    controls = P["arms"](variant, checkpoint, scorer, variants)
    swap = "required-off" if "--required-answers" in variants[variant] else "required-first"
    return [*controls, swap, "no-contexts"]


command = partial(P["command"], variants=VARIANTS, selector=arms)


if __name__ == "__main__":
    P["execute"](__doc__, VARIANTS, SEEDS, arms)

