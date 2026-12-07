"""The kernel on the List Function 250 in the trial form, beside the published human and model
data of Rule et al. (OSF gq2hj). Accuracy is the share of trials answered exactly; trial 1 has no
example, and the kernel is counted wrong there.

    python3 -I lf250_score.py OSF-DIRECTORY RESULT-DIRECTORY
"""
import csv
import math
import os
import sys
from collections import defaultdict

osf, res = sys.argv[1], sys.argv[2]
mean = lambda xs: sum(xs) / len(xs) if xs else float("nan")
truth = lambda v: str(v).strip().lower() in ("1", "true")

# --- the kernel: trial t = given t-1 examples
kernel = defaultdict(dict)          # id -> trial -> (guess right, accepted and right)
cells = defaultdict(int)
for given in range(1, 11):
    for line in open(os.path.join(res, "lf250-given%02d.txt" % given)):
        head = line.split(" | ")[0].split()
        guess = int(head[6].split("=")[1])
        kernel[head[0]][given + 1] = (guess == 1, head[2] == "sound")
        cells[head[0]] += int(head[3])
ids = sorted(kernel)
for i in ids:
    kernel[i][1] = (False, False)


def kernel_acc(which, subset, trials=range(1, 12)):
    return mean([kernel[i][t][which] for i in subset for t in trials])


first100 = [i for i in ids if int(i[1:]) <= 100]
print("kernel (v2 default search, no library, 50M cells a trial, ordering 1):")
print("   best guess: all 250 %.3f; c001-c100 %.3f.   accepted programs only: all 250 %.3f; c001-c100 %.3f" % (
    kernel_acc(0, ids), kernel_acc(0, first100), kernel_acc(1, ids), kernel_acc(1, first100)))
print("   by trial (best guess, all 250): " + " ".join("%d:%.2f" % (t, kernel_acc(0, ids, [t])) for t in range(1, 12)))
print("   functions never right on any trial: %d of 250, %d of the first 100; right on the last trial: %d of 250" % (
    sum(1 for i in ids if not any(kernel[i][t][0] for t in range(1, 12))),
    sum(1 for i in first100 if not any(kernel[i][t][0] for t in range(1, 12))),
    sum(1 for i in ids if kernel[i][11][0])))
print("   cells: %.1f million a function for its 10 searches, on average" % (mean([cells[i] for i in ids]) / 1e6))

# --- humans
human = defaultdict(list)
human_trial = defaultdict(list)
for row in csv.DictReader(open(os.path.join(osf, "predictions.csv"))):
    human[row["id"]].append(truth(row["accuracy"]))
    human_trial[int(row["block_trial"])].append(truth(row["accuracy"]))
h_all = mean([mean(v) for v in human.values()])
h_100 = mean([mean(human[i]) for i in first100 if i in human])
print("\nhumans: %d functions with data; mean of per-function accuracy %.3f (c001-c100: %.3f)" % (len(human), h_all, h_100))
print("   by trial: " + " ".join("%d:%.2f" % (t, mean(human_trial[t])) for t in sorted(human_trial)))

# --- published models, per function then averaged
for name in ("mpl", "fleet", "codex", "enumeration", "metagol", "robustfill"):
    path = os.path.join(osf, name + ".csv")
    groups = defaultdict(lambda: defaultdict(list))
    for row in csv.DictReader(open(path)):
        key = name
        if name in ("mpl", "fleet"):
            if row.get("mode", "Online") != "Online" or row.get("lesion", "None") not in ("None", "", None):
                continue
            key = "%s, %s steps" % (name, row["steps"])
        if name == "codex":
            key = "codex, " + row["source"]
        groups[key][row["id"]].append(truth(row["accuracy"]))
    for key in sorted(groups):
        g = groups[key]
        print("%-28s %3d functions   mean per-function accuracy %.3f   never right %d" % (
            key, len(g), mean([mean(v) for v in g.values()]), sum(1 for v in g.values() if not any(v))))

# --- does the kernel find hard what people find hard?
common = [i for i in ids if i in human]
x = [mean([kernel[i][t][0] for t in range(1, 12)]) for i in common]
y = [mean(human[i]) for i in common]
mx, my = mean(x), mean(y)
r = sum((a - mx) * (b - my) for a, b in zip(x, y)) / math.sqrt(sum((a - mx) ** 2 for a in x) * sum((b - my) ** 2 for b in y))
print("\ncorrelation of per-function accuracy, kernel against humans, %d functions: r = %.2f" % (len(common), r))
