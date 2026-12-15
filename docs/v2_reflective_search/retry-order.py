"""Predict each open queue again from completed jobs, outside the learner.

Regenerate the shuffle with the same random number implementation. Rebuild
the open population from solve jobs. Predict within each visit number
before reading any of the current cohort's outcomes.
"""
from argparse import ArgumentParser
from collections import Counter, defaultdict
from pathlib import Path
import json
import math
import re
import runpy
import subprocess

HERE = Path(__file__).resolve().parent
F = runpy.run_path(str(HERE / "forecast.py"))


def cohorts(run, jobs):
    sequence = defaultdict(list)
    with (run / "events.sexp").open() as source:
        for i, r in enumerate(jobs, 1):
            line = next(source)
            assert line.startswith(f'(:step {i} :job :{r["kind"]} ') and int(r["step"]) == i
            number = int(re.search(r" :round (\d+) :new-time ", line)[1])
            sequence[number].append(r)
    assert list(sequence) == list(range(len(sequence)))
    return list(sequence.values())


def shuffled(run, groups, seed):
    # The agenda pushes a problem on first attempt, then removes it from
    # the frontier once it has a consistent answer. Determine sizes only.
    open_cases = set()
    sizes = []
    for group in groups[:-1]:
        for r in group:
            if r["kind"] == "solve":
                if F["accepted"](r):
                    open_cases.discard(r["id"])
                else:
                    open_cases.add(r["id"])
        sizes.append(len(open_cases))
    data = subprocess.check_output(["sbcl", "--script", HERE / "draws.lisp", str(seed)],
                                   input=" ".join(map(str, sizes)), text=True)
    perms = [list(map(int, s.split())) for s in data.splitlines()]
    assert [len(order) for order in perms] == sizes
    return [[]] + perms


def mixture():
    # Match the running kernel's gauge. An additive constant cancels
    # analytically but can change a floating-point tie after many updates.
    fields = F["BASIC"] + F["STRUCTURE"]
    return [F["Partition"]("constant", math.log(len(fields))),
            *(F["Partition"](key, 0.) for key in fields)]


def score(prev, models, visit):
    parts = models.get(visit)
    if not parts:
        return 0.5
    # Sum sequentially before normalizing as in RETRY-SCORE. Python
    # sum() can use compensated summation here.
    best = max(part.log_weight for part in parts)
    hit = total = 0.
    for part in parts:
        w = math.exp(part.log_weight - best)
        hit += w * part.predict(prev)
        total += w
    return hit / total


def measure(run, jobs):
    settings = json.loads((run / "manifest.json").read_text())["settings"]
    ranked = settings["rank_retries"]
    groups = cohorts(run, jobs)
    perms = shuffled(run, groups, settings["seed"])
    models, counts, previous = {}, Counter(), {}
    for number, (group, perm) in enumerate(zip(groups, perms)):
        pending = [k for k, r in reversed(previous.items()) if not F["accepted"](r)]
        assert len(perm) == len(pending)
        items = [pending[i] for i in perm if int(pending[i]) >= 61]
        assert all(counts[k] < 4 for k in items), "Check equal-cap eligibility before extending the study"
        # With fewer than four visits, the next allowance always rises.
        # Priority and eligibility among catalog slots cannot change the
        # relative order of these questions.
        plain = sorted(items, key=counts.get)
        forecasts = {k: score(previous[k], models, counts[k]+1) for k in plain} if ranked else {}
        expected = sorted(plain, key=lambda k: (counts[k], -forecasts.get(k, 0.5)))
        actual = [r["id"] for r in group if r["kind"] == "solve" and int(r["id"]) >= 61
                  and r["id"] in previous]
        assert len(set(actual)) == len(actual)
        for i, chosen in enumerate(actual):
            assert chosen == expected[i], (run, number, i, chosen, expected[i],
                                           forecasts.get(chosen), forecasts.get(expected[i]))
        if actual:
            yield dict(run=run.name, cohort=number, step=int(group[0]["step"]),
                       open=len(items), selected=len(actual),
                       moved=sum(x != y for x, y in zip(actual, plain)),
                       different=len(set(actual) - set(plain[:len(actual)])),
                       choices=",".join(actual))
        for r in group:
            if r["kind"] != "solve":
                continue
            k = r["id"]
            counts[k] += 1
            if int(k) >= 61 and k in previous:
                prev = previous[k]
                assert not F["accepted"](prev) and int(r["budget"]) > int(prev["budget"])
                if ranked:
                    if counts[k] not in models:
                        models[counts[k]] = mixture()
                    for p in models[counts[k]]:
                        p.observe(prev, F["accepted"](r))
            previous[k] = r


if __name__ == "__main__":
    cli = ArgumentParser(description=__doc__)
    cli.add_argument("run", type=Path)
    cli.add_argument("jobs", type=Path)
    cli.add_argument("out", type=Path)
    opt = cli.parse_args()
    scores = list(measure(opt.run, F["read"](opt.jobs)))
    assert scores
    F["save"](opt.out, scores)
