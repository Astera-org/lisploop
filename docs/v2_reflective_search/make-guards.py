"""Test data for the conditional part of an integer transition."""
import argparse
import random
import runpy
from pathlib import Path

base = runpy.run_path(str(Path(__file__).with_name("make-recurrences.py")))
act, render = base["act"], base["render"]


def arithmetic(rng, ops):
    if not ops:
        return rng.choice(("s", "x", 0, 1))
    L = rng.randrange(ops)
    return rng.choice(("+","-","*")), arithmetic(rng, L), arithmetic(rng, ops - 1 - L)


def rule(rng, group, depth):
    first = rng.randrange(1 + depth)
    if group == "fault":
        bad = (rng.choice(("/", "mod")), arithmetic(rng, first), rng.choice(("s","x")))
        return ("try", bad, arithmetic(rng, depth-first)), 5 + 2*depth
    left = "x" if group == "item" else "s"
    right = rng.choice((0,1) if group == "item" else (0,1,"x"))
    guard = (rng.choice(("=", "<")), *rng.sample((left,right),2))
    return ("if", guard, arithmetic(rng, first), arithmetic(rng, depth-first)), 6 + 2*depth


def execute(expression, initial, xs, outcomes):
    trace = []
    s = initial
    op, *children = expression
    for x in xs:
        if op == "if":
            (cmp_op, term, term2), yes, no = children
            a, b = act(term, xs, s, x), act(term2, xs, s, x)
            which = (a < b) if cmp_op == "<" else (a == b)
            s = act(yes if which else no, xs, s, x)
        else:
            assert op == "try"
            try:
                s = act(children[0], xs, s, x)
                which = True
            except ZeroDivisionError:
                s = act(children[1], xs, s, x)
                which = False
        outcomes.add(which)
        if abs(s) > 10**9:
            raise OverflowError
        trace.append(s)
    return s, tuple(trace)


def tasks(seed):
    rng = random.Random(seed)
    generation, *panels = base["frame"](rng)
    unique = set()
    for group in ("item", "state", "fault"):
        for depth in (1,2):
            accepted = 0
            for i in range(1,200001):
                if accepted == 32:
                    break
                body, size = rule(rng, group, depth)
                initial = rng.randrange(2)
                if not {"s","x"} <= set(render(body).replace("("," ").replace(")"," ").split()):
                    continue
                paths = set()
                try:
                    sig = tuple(execute(body, initial, xs, paths)[0] for xs in generation)
                    if len(paths) != 2 or len(set(sig)) < 4 or sig in unique:
                        continue
                    rows = [[(xs, execute(body, initial, xs, set())) for xs in frame] for frame in panels]
                except OverflowError:
                    continue
                unique.add(sig)
                accepted += 1
                for j, name in enumerate(("last","trace")):
                    pairs = [tuple(((xs,), answer[j]) for xs, answer in block) for block in rows]
                    yield (":id", len(unique), ":case", ":"+name, ":group", ":"+group,
                           ":trial", i, ":size", size, ":body", body, ":start", initial,
                           ":rows", pairs[0], ":test", pairs[1], ":wide", pairs[2])
            if accepted != 32:
                raise ValueError(f"Only {accepted} distinct terms for {group}/{depth}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("forms", type=Path)
    parser.add_argument("--seed", type=int, default=20261219)
    args = parser.parse_args()
    with args.forms.open("w") as out:
        for task in tasks(args.seed):
            print(render(task), file=out)
