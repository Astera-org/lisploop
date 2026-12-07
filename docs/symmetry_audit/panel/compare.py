"""Compare the arms of the panel for symmetry and reorientation, task by task.

    python3 docs/symmetry_audit/panel/compare.py ARM...     (the first arm is the base)

It reads v2/gates/results/symmetry-ARM.txt, which gates/symmetry.lisp writes: one line for
each task. An arm given as LABEL=FILE is read from FILE, a path from v2/gates/results/laws/:
the arms that were measured in a scratch copy are kept there under rivals/, so

    python3 docs/symmetry_audit/panel/compare.py law own=rivals/symmetry-law.txt

compares the route as built with the route when a term's own level is compared.

It prints, for each family, the verdicts of each arm side by side; the cells of each arm; the
tasks on which a law gave a term that met the rows; every task whose verdict differs between
the first arm and another; every impostor; and the cells on the tasks that the first two arms
both solve soundly.
"""
import os
import sys
from collections import OrderedDict, defaultdict

HERE = os.path.dirname(os.path.abspath(__file__))
RESULTS = os.path.join(HERE, "..", "..", "..", "v2", "gates", "results")
VERDICTS = ["sound", "impostor", "undetermined", "unsolved"]


def read(arm):
    tasks = OrderedDict()
    path = (os.path.join(RESULTS, "laws", arm.split("=", 1)[1]) if "=" in arm
            else os.path.join(RESULTS, f"symmetry-{arm}.txt"))
    for line in open(path):
        head, made, program = [part.strip() for part in line.rstrip("\n").split(" | ", 2)]
        name, family, half, verdict, work, seconds, fitting = head.split()
        tasks[name] = dict(family=family, half=half, verdict=verdict, work=int(work),
                           seconds=float(seconds), fitting=int(fitting), made=made,
                           program=program)
    return tasks


def main():
    given = sys.argv[1:]
    arms = [arm.split("=", 1)[0] for arm in given]
    runs = {arm: read(source) for arm, source in zip(arms, given)}
    first = runs[arms[0]]
    families = list(OrderedDict.fromkeys(t["family"] for t in first.values()))
    for arm in arms:
        if list(runs[arm]) != list(first):
            sys.exit(f"arm {arm} has other tasks than arm {arms[0]}")

    def names_of(family):
        return [n for n, t in first.items() if family in (t["family"], "in all")]

    print("Verdicts by family: sound / impostor / not determined / unsolved")
    print(f"{'family':18} {'tasks':>5}  " + "  ".join(f"{arm:>16}" for arm in arms))
    for family in families + ["in all"]:
        names, cells = names_of(family), []
        for arm in arms:
            counts = [sum(1 for n in names if runs[arm][n]["verdict"] == v) for v in VERDICTS]
            other = len(names) - sum(counts)
            cells.append("/".join(str(c) for c in counts) + (f" +{other}" if other else ""))
        print(f"{family:18} {len(names):>5}  " + "  ".join(f"{c:>16}" for c in cells))

    print("\nCells by family, in millions, and seconds")
    print(f"{'family':18} " + "  ".join(f"{arm:>18}" for arm in arms))
    for family in families + ["in all"]:
        names, cells = names_of(family), []
        for arm in arms:
            work = sum(runs[arm][n]["work"] for n in names) / 1e6
            seconds = sum(runs[arm][n]["seconds"] for n in names)
            cells.append(f"{work:10,.0f} {seconds:7.1f}")
        print(f"{family:18} " + "  ".join(f"{c:>18}" for c in cells))

    print("\nTasks on which a law gave a term that met the rows, and how many of them are sound")
    for arm in arms[1:]:
        by = OrderedDict()
        for n, t in runs[arm].items():
            if t["fitting"] > 0:
                entry = by.setdefault(t["family"], [0, 0])
                entry[0] += 1
                entry[1] += t["verdict"] == "sound"
        print(f"  arm {arm}: " + ", ".join(f"{f} {a} ({s} sound)" for f, (a, s) in by.items()))

    for arm in arms[1:]:
        print(f"\nTasks whose verdict differs between arm {arms[0]} and arm {arm}")
        moves = OrderedDict()
        for n, t in first.items():
            u = runs[arm][n]
            if t["verdict"] != u["verdict"]:
                moves.setdefault((t["family"], t["verdict"], u["verdict"]), []).append(n)
        for (family, a, b), names in moves.items():
            print(f"  {family}: {a} -> {b}: {len(names)}")
        for (family, a, b), names in moves.items():
            if "impostor" in (a, b) or a == "sound":
                for n in names:
                    print(f"    {n} {family} {a} -> {b}")
                    print(f"      made from: {first[n]['made']}")
                    print(f"      {arms[0]}: {first[n]['program']}")
                    print(f"      {arm}: {runs[arm][n]['program']}")

    print("\nImpostors")
    for arm in arms:
        for n, t in runs[arm].items():
            if t["verdict"] == "impostor":
                print(f"  {arm} {n} {t['family']} (terms from a law that met the rows: {t['fitting']})")
                print(f"      made from: {t['made']}")
                print(f"      returned:  {t['program']}")

    if len(arms) > 1:
        print(f"\nTasks sound in both arm {arms[0]} and arm {arms[1]}: cells of each, in millions")
        a, b = runs[arms[0]], runs[arms[1]]
        by = OrderedDict()
        for n in a:
            if a[n]["verdict"] == "sound" and b[n]["verdict"] == "sound":
                entry = by.setdefault(a[n]["family"], [0, 0, 0])
                entry[0] += 1
                entry[1] += a[n]["work"]
                entry[2] += b[n]["work"]
        for family, (count, wa, wb) in by.items():
            print(f"  {family:18} {count:>4} tasks  {wa / 1e6:10,.1f}  {wb / 1e6:10,.1f}")
        print(f"  {'in all':18} {sum(v[0] for v in by.values()):>4} tasks  "
              f"{sum(v[1] for v in by.values()) / 1e6:10,.1f}  "
              f"{sum(v[2] for v in by.values()) / 1e6:10,.1f}")


main()
