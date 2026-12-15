"""Produce matched scalar and trajectory tasks using independent integer evaluation."""
import argparse
import random
from pathlib import Path

OPS = ("+", "-", "*", "/", "mod")
COUNTS = ((3, 5, 32), (6, 7, 48), (8, 9, 48))


def transition(rng, size):
    if size == 1:
        return rng.choice(("s", "x", 0, 1))
    if size == 2:
        return ("length", "xs")
    i = rng.randrange(1, size - 1)
    return rng.choice(OPS), transition(rng, i), transition(rng, size - 1 - i)


def act(tree, xs, state, x):
    if tree == "s":
        return state
    if tree == "x":
        return x
    if isinstance(tree, int):
        return tree
    op = tree[0]
    if op == "length":
        return len(xs)
    a, b = (act(child, xs, state, x) for child in tree[1:])
    if op == "+":
        return a + b
    if op == "-":
        return a - b
    if op == "*":
        return a * b
    if op == "/":
        return a // b
    assert op == "mod"
    return a % b


def step(tree, start, xs):
    state = start
    trace = []
    for x in xs:
        state = act(tree, xs, state, x)
        if abs(state) > 10 ** 9:
            raise OverflowError
        trace.append(state)
    return state, tuple(trace)


def frame(rng):
    seen = set()

    def sample(n, low, high, radius):
        result = []
        while len(result) < n:
            xs = tuple(rng.randint(-radius, radius) for _ in range(rng.randint(low, high)))
            if xs not in seen:
                seen.add(xs)
                result.append(xs)
        return result

    return (sample(64, 2, 7, 6), [()] + sample(15, 1, 6, 5),
            sample(96, 1, 6, 5), sample(96, 7, 12, 12))


def render(t):
    if isinstance(t, tuple):
        return "(" + " ".join(map(render, t)) + ")"
    return str(t)


def problems(seed):
    rng = random.Random(seed)
    generation, *tests = frame(rng)
    novel = set()
    for low, high, amount in COUNTS:
        count = 0
        for trial in range(1, 200001):
            if count == amount:
                break
            size = rng.randint(low, high)
            t = transition(rng, size)
            start = rng.randrange(2)
            # The names in LENGTH XS are distinct from the variables S and X.
            atoms = render(t).replace("(", " ").replace(")", " ").split()
            if not {"s", "x"} <= set(atoms):
                continue
            try:
                signature = tuple(step(t, start, xs)[0] for xs in generation)
                if len(set(signature)) < 2 or signature in novel:
                    continue
                frames = [[(xs, step(t, start, xs)) for xs in block] for block in tests]
            except (ZeroDivisionError, OverflowError):
                continue
            novel.add(signature)
            count += 1
            for ix, name in enumerate(("last", "trace")):
                rows = [tuple(((xs,), answers[ix]) for xs, answers in block) for block in frames]
                yield (":id", len(novel), ":case", ":" + name, ":size", size,
                       ":body", t, ":start", start, ":trial", trial, ":rows", rows[0],
                       ":test", rows[1], ":wide", rows[2])
        if count != amount:
            raise ValueError(f"Only {count} qualifying transitions for sizes {low} to {high}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("forms", type=Path)
    parser.add_argument("--seed", type=int, default=20261218)
    args = parser.parse_args()
    with args.forms.open("w") as output:
        for problem in problems(args.seed):
            print(render(problem), file=output)
