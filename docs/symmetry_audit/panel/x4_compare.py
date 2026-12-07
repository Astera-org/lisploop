"""Compare arms of X4 task by task, on the held-out tasks.

    python3 docs/symmetry_audit/panel/x4_compare.py ARM...     (the first arm is the base)

It reads v2/gates/results/x4-ARM.txt, which gates/x4.lisp writes: one line for each task. An
arm given as LABEL=FILE is read from FILE, a path from v2/gates/results/laws/.

It prints the verdicts and the cells of each arm; every task whose verdict differs between the
first arm and another, with the programs when a sound task or an impostor is among them; and
the cells on the tasks that the first arm and each other arm both solve soundly.
"""
import os
import sys
from collections import OrderedDict

HERE = os.path.dirname(os.path.abspath(__file__))
RESULTS = os.path.join(HERE, "..", "..", "..", "v2", "gates", "results")
VERDICTS = ["sound", "impostor", "underdetermined", "unsolved"]


def read(arm):
    tasks = OrderedDict()
    path = (os.path.join(RESULTS, "laws", arm.split("=", 1)[1]) if "=" in arm
            else os.path.join(RESULTS, f"x4-{arm}.txt"))
    for line in open(path):
        head, made, program = [part.strip() for part in line.rstrip("\n").split(" | ", 2)]
        name, operators, half, verdict, work, seconds = head.split()
        if half != "held-out":
            continue
        if verdict.startswith("underdetermined"):
            verdict = "underdetermined"
        tasks[name] = dict(operators=int(operators), verdict=verdict, work=int(work),
                           seconds=float(seconds), made=made, program=program)
    return tasks


def main():
    given = sys.argv[1:]
    arms = [arm.split("=", 1)[0] for arm in given]
    runs = {arm: read(source) for arm, source in zip(arms, given)}
    first = runs[arms[0]]
    for arm in arms:
        if list(runs[arm]) != list(first):
            sys.exit(f"arm {arm} has other tasks than arm {arms[0]}")

    print(f"{len(first)} held-out tasks. Verdicts: sound / impostor / not determined / unsolved")
    for arm in arms:
        counts = [sum(1 for t in runs[arm].values() if t["verdict"] == v) for v in VERDICTS]
        other = len(first) - sum(counts)
        work = sum(t["work"] for t in runs[arm].values())
        seconds = sum(t["seconds"] for t in runs[arm].values())
        print(f"  {arm:10} " + "/".join(str(c) for c in counts) + (f" +{other}" if other else "")
              + f"   {work / 1e6:8,.0f} million cells   {seconds:6.1f} s")

    for arm in arms[1:]:
        print(f"\nTasks whose verdict differs between arm {arms[0]} and arm {arm}")
        moves = OrderedDict()
        for n, t in first.items():
            u = runs[arm][n]
            if t["verdict"] != u["verdict"]:
                moves.setdefault((t["verdict"], u["verdict"]), []).append(n)
        for (a, b), names in moves.items():
            print(f"  {a} -> {b}: {len(names)}")
        for (a, b), names in moves.items():
            if "impostor" in (a, b) or a == "sound":
                for n in names:
                    u = runs[arm][n]
                    print(f"    {n} {a} -> {b}   cells {first[n]['work']:,} -> {u['work']:,}")
                    print(f"      made from: {first[n]['made']}")
                    print(f"      {arms[0]}: {first[n]['program']}")
                    print(f"      {arm}: {u['program']}")

        both = [n for n in first
                if first[n]["verdict"] == "sound" and runs[arm][n]["verdict"] == "sound"]
        wa = sum(first[n]["work"] for n in both)
        wb = sum(runs[arm][n]["work"] for n in both)
        more = [runs[arm][n]["work"] - first[n]["work"] for n in both]
        print(f"\n  sound in both {arms[0]} and {arm}: {len(both)} tasks, "
              f"{wa / 1e6:,.1f} and {wb / 1e6:,.1f} million cells; "
              f"{sum(1 for m in more if m > 0)} tasks cost more, {sum(1 for m in more if m < 0)} less")


main()
