"""Replay a training policy with one observation per task from a frozen potential outcome table."""
from argparse import ArgumentParser
from collections import Counter, defaultdict
import csv
import lzma
from pathlib import Path
import random
from statistics import mean

ARMS = ("activepacked", "archive", "used", "roots", "plain")
BUDGET = 5_000_000
TRIALS = 256


def read(prefix):
    table = {}
    signatures = None
    for name in ARMS:
        file = f"{prefix}-{name}.tsv"
        with (open(file) if Path(file).is_file() else lzma.open(file + ".xz", "rt")) as f:
            rows = list(csv.DictReader(f, delimiter="\t"))
        assert [int(r["id"]) for r in rows] == list(range(61, 445))
        assert all(r["arm"] == name and int(r["given"]) == 32 for r in rows)
        sig = [r["signature"] for r in rows]
        assert signatures is None or signatures == sig
        signatures = sig
        table[name] = [(int(r["status"] == "consistent"), int(r["wide"] == "checked"), int(r["paid"]))
                       for r in rows]
    return signatures, table


def run(sig, table, policy, seed):
    order = list(range(len(sig)))
    random.Random(seed).shuffle(order)
    rng = random.Random(seed + 10000)
    count = Counter()
    posterior = defaultdict(lambda: {a: [1, BUDGET] for a in ARMS})
    reward = correct = paid = 0
    for i in order:
        model = posterior[sig[i] if policy == "signature" else None]
        if policy == "random":
            arm = rng.choice(ARMS)
        elif policy in ARMS:
            arm = policy
        else:
            def sample(name):
                hits, cells = model[name]
                return rng.gammavariate(hits, BUDGET / cells)
            arm = max(ARMS, key=sample)
        # Only this observation enters the next prediction.
        accepted, wide, work = table[arm][i]
        model[arm][0] += accepted
        model[arm][1] += work
        count[arm] += 1
        paid += work
        reward += accepted
        correct += accepted * wide
    return (correct, reward-correct, paid, *(count[name] for name in ARMS))


def report(prefix):
    print(f"One observation per task. {TRIALS} permutations, seeds 0 through {TRIALS-1}.")
    print("Context is known before the choice. Selection overhead excluded. Wrong after admission only.")
    print("model scheduler checked bad_wide work delta_best_checked coverage95_lo coverage95_hi", *ARMS)
    for key in ("b1901", "b2919", "t1901", "t2919"):
        sig, table = read(f"{prefix}-{key}")
        high = max(run(sig, table, a, 0)[0] for a in ARMS)
        for policy in (*ARMS, "random", "pooled", "signature"):
            result = [run(sig, table, policy, i) for i in range(TRIALS if policy not in ARMS else 1)]
            good, bad, price, *choices = map(mean, zip(*result))
            solves = sorted(res[0] for res in result)
            cut = int(len(solves) * 0.025)
            print(key, policy, f"{good:.2f}", f"{bad:.2f}", round(price), f"{good-high:+.2f}",
                  solves[cut], solves[-1-cut], *(f"{c:.1f}" for c in choices))


if __name__ == "__main__":
    cli = ArgumentParser(description=__doc__)
    cli.add_argument("prefix")
    report(cli.parse_args().prefix)
