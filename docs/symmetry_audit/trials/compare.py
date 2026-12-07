"""Compare the per-task lines of two arms of the X4 trial.
usage: compare.py BASE OTHER   (names of files in out/, without .txt)"""
import sys

S = "out/"


def read(name):
    tasks = {}
    for line in open(S + name + ".txt"):
        if not line.startswith("task-"):
            continue
        head, _, program = line.rstrip("\n").partition(" | ")
        parts = head.split(" ", 4)
        tasks[parts[0]] = dict(functions=int(parts[1]), verdict=parts[2], cells=int(parts[3]),
                               laws=parts[4], program=program)
    return tasks


base, other = read(sys.argv[1]), read(sys.argv[2])
print(f"{sys.argv[1]} against {sys.argv[2]}: {len(base)} tasks")
moves = {}
for name in base:
    key = (base[name]["verdict"], other[name]["verdict"])
    moves[key] = moves.get(key, 0) + 1
for (a, b), count in sorted(moves.items()):
    if a != b:
        print(f"   {a:>13} -> {b:<13} {count}")
for name in sorted(base):
    a, b = base[name], other[name]
    if a["verdict"] != b["verdict"]:
        print(f" {name} ({a['functions']} functions): {a['verdict']} at {a['cells']:,} cells"
              f" -> {b['verdict']} at {b['cells']:,}; laws {b['laws']}")
        print(f"      was  {a['program']}")
        print(f"      now  {b['program']}")
# cells on the tasks that are sound in both arms
both = [n for n in base if base[n]["verdict"] == "sound" and other[n]["verdict"] == "sound"]
ca = sum(base[n]["cells"] for n in both)
cb = sum(other[n]["cells"] for n in both)
print(f" on the {len(both)} tasks sound in both: {ca:,} cells against {cb:,}"
      f" ({100.0 * (cb - ca) / ca:+.1f}%)")
for k in (2, 3, 4):
    sel = [n for n in both if base[n]["functions"] == k]
    ca = sum(base[n]["cells"] for n in sel)
    cb = sum(other[n]["cells"] for n in sel)
    if ca:
        print(f"    {k} functions, {len(sel)} tasks: {ca:,} against {cb:,}"
              f" ({100.0 * (cb - ca) / ca:+.1f}%)")
same = sum(1 for n in both if base[n]["program"] == other[n]["program"])
print(f" of those, the same program in both: {same}")
