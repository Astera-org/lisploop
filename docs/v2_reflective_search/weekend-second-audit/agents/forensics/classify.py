# Manual classification of the 191 commentary messages that are followed by working-tree kernel edits.
# A = fixes a defect named in the first-turn audit; D = mechanism stated as a design/experiment before any failure
# I = merge into the working kernel of a prototype that was measured first (opt-in); R = reaction to a run/test/probe that
# failed, crashed, regressed or returned a bad number; M = accounting, reporting, refactor, removal, speedup.
import json, collections
G = json.load(open("/tmp/claude-1000/s/059147338321/scratchpad/agents/forensics/edit_groups.json"))
cls = {}
def put(c, s):
    for x in s.split(): cls[int(x)] = c
put("A", "9 10 11 12 15 20 21")
put("D", "16 18 22 26 28 30 34 37 38 47 48 49 50 56 59 62 65 66 70 76 77 78 81 82 83 91 93 100 113 119 137 144 145 153 165 174 177 178 192 199 202 207 217 219 242 245 246 255 262 268 297 307 404 446 455 465 474 477 479 506 533 652 693 885 929 939 957 1078")
put("I", "384 426 443 453 488 794 852 922 970 1012 1046 1072 1162 1179 1003")
put("R", "13 14 19 23 24 29 31 32 33 36 39 42 43 44 45 52 68 69 72 73 74 86 88 94 95 96 98 105 107 108 109 110 116 120 125 129 138 151 157 160 179 204 218 226 239 241 266 275 276 277 299 300 302 303 304 305 313 348 440 445 452 466 527 572 574 575 649 656 672 680 681 682 685 697 786 793 795 876 895 943 1005 1039 1054 1074")
put("M", "64 104 118 124 167 172 181 198 318 319 375 442 482 580 837 1073 1163")
missing = [k for k in G if int(k) not in cls]
print("unclassified:", missing)
cm = collections.Counter(); cc = collections.Counter(); files = collections.defaultdict(collections.Counter)
for k, g in G.items():
    c = cls.get(int(k), "?"); cm[c] += 1; cc[c] += g["calls"]
    for f, n in g["files"].items(): files[c][f] += n
print("messages by class:", dict(cm)); print("edit calls by class:", dict(cc), "total", sum(cc.values()))
for c in "ADIRM":
    print(c, files[c].most_common(8))
json.dump(cls, open("/tmp/claude-1000/s/059147338321/scratchpad/agents/forensics/edit_classes.json", "w"))
