"""How much of an Omniglot drawing is a discrete code, and how far does the code alone go?

    python3 -I omniglot_probe.py STROKES-DIRECTORY [TOLERANCE]

Each drawing is turned into a symbolic code: every pen stroke is simplified to a polyline
(Ramer-Douglas-Peucker, TOLERANCE in the units of the file, where a glyph spans about 105),
and every segment becomes one of 8 compass directions, with repeats merged. Reported:
  1. the size of a drawing as points, as segments, and in bits under a plain code;
  2. agreement between the 20 drawers of a character: stroke count, and the code;
  3. reuse of stroke codes across characters;
  4. one-shot classification within an alphabet (20-way, one drawer as the examples and
     another as the queries), by edit distance on the code alone, by a geometric distance
     on the points alone (modified Hausdorff), and by the two in sequence.
"""
import math
import os
import random
import sys
from collections import Counter, defaultdict

root = sys.argv[1]
TOL = float(sys.argv[2]) if len(sys.argv) > 2 else 6.0


def read_drawing(path):
    strokes, cur = [], []
    for line in open(path):
        line = line.strip()
        if line == "START":
            cur = []
        elif line == "BREAK":
            if cur:
                strokes.append(cur)
            cur = []
        elif line:
            x, y, _ = line.split(",")
            cur.append((float(x), float(y)))
    if cur:
        strokes.append(cur)
    return strokes


def rdp(points, tol):
    if len(points) < 3:
        return points[:]
    (x1, y1), (x2, y2) = points[0], points[-1]
    dx, dy = x2 - x1, y2 - y1
    norm = math.hypot(dx, dy)
    best, where = -1.0, 0
    for k in range(1, len(points) - 1):
        px, py = points[k]
        d = abs(dy * (px - x1) - dx * (py - y1)) / norm if norm > 1e-9 else math.hypot(px - x1, py - y1)
        if d > best:
            best, where = d, k
    if best <= tol:
        return [points[0], points[-1]]
    return rdp(points[:where + 1], tol)[:-1] + rdp(points[where:], tol)


def stroke_code(points):
    """A string over 0..7 (compass directions of the simplified polyline, repeats merged), or
    '.' for a dot, with the segment lengths beside it."""
    poly = rdp(points, TOL)
    code, lengths = [], []
    for (x1, y1), (x2, y2) in zip(poly, poly[1:]):
        length = math.hypot(x2 - x1, y2 - y1)
        if length < TOL:
            continue
        d = int(round(math.atan2(y2 - y1, x2 - x1) / (math.pi / 4))) % 8
        if code and code[-1] == d:
            lengths[-1] += length
        else:
            code.append(d)
            lengths.append(length)
    if not code:
        return ".", [0.0]
    return "".join(map(str, code)), lengths


def reverse_code(code):
    return code if code == "." else "".join(str((int(c) + 4) % 8) for c in reversed(code))


def drawing_code(strokes):
    return "|".join(stroke_code(s)[0] for s in strokes)


def canonical_code(strokes):
    """The code with each stroke in the direction that sorts first, and the strokes sorted:
    what is left when the order and direction of drawing are forgotten."""
    return "|".join(sorted(min(c, reverse_code(c)) for c in (stroke_code(s)[0] for s in strokes)))


def edit(a, b):
    prev = list(range(len(b) + 1))
    for i, ca in enumerate(a, 1):
        cur = [i]
        for j, cb in enumerate(b, 1):
            cur.append(min(prev[j] + 1, cur[-1] + 1, prev[j - 1] + (ca != cb)))
        prev = cur
    return prev[-1]


def cloud(strokes, n=64):
    pts = [p for s in strokes for p in s]
    step = max(1, len(pts) // n)
    pts = pts[::step]
    cx = sum(p[0] for p in pts) / len(pts)
    cy = sum(p[1] for p in pts) / len(pts)
    return [(x - cx, y - cy) for x, y in pts]


def mhd(a, b):
    def one(p, q):
        return sum(min(math.hypot(x - u, y - v) for u, v in q) for x, y in p) / len(p)
    return max(one(a, b), one(b, a))


# --- read everything
data = {}   # alphabet -> character -> drawer -> strokes
for alphabet in sorted(os.listdir(root)):
    for character in sorted(os.listdir(os.path.join(root, alphabet))):
        for name in sorted(os.listdir(os.path.join(root, alphabet, character))):
            drawer = int(name.split("_")[1].split(".")[0])
            data.setdefault(alphabet, {}).setdefault(character, {})[drawer] = read_drawing(
                os.path.join(root, alphabet, character, name))
drawings = [(a, c, d, s) for a in data for c in data[a] for d, s in data[a][c].items()]
print("%s: %d alphabets, %d characters, %d drawings; tolerance %.1f" % (
    os.path.basename(root.rstrip("/")), len(data), sum(len(v) for v in data.values()), len(drawings), TOL))

# --- 1. sizes
points = [sum(len(s) for s in st) for _, _, _, st in drawings]
nstrokes = [len(st) for _, _, _, st in drawings]
segs = [sum(len(stroke_code(s)[0]) for s in st) for _, _, _, st in drawings]
mean = lambda xs: sum(xs) / len(xs)
med = lambda xs: sorted(xs)[len(xs) // 2]
print("\n1. size of a drawing: points mean %.0f median %d; strokes mean %.2f median %d; segments mean %.1f median %d" % (
    mean(points), med(points), mean(nstrokes), med(nstrokes), mean(segs), med(segs)))
# bits: raw = 2 x 7 bits a point (a 105 x 105 grid); code = 3 bits a direction + 4 bits a
# length + 14 bits for the start of each stroke
raw_bits = [14 * p for p in points]
code_bits = [7 * g + 14 * n for g, n in zip(segs, nstrokes)]
print("   bits: points on a 105-grid %.0f; direction-and-length code with a start for each stroke %.0f (%.1fx fewer)" % (
    mean(raw_bits), mean(code_bits), mean(raw_bits) / mean(code_bits)))

# --- 2. agreement between drawers of one character
same_count = same_code = same_canon = pairs = 0
modal_count, modal_code, modal_canon, distinct = [], [], [], []
for a in data:
    for c in data[a]:
        ds = list(data[a][c].values())
        counts = [len(s) for s in ds]
        codes = [drawing_code(s) for s in ds]
        canons = [canonical_code(s) for s in ds]
        modal_count.append(Counter(counts).most_common(1)[0][1] / len(ds))
        modal_code.append(Counter(codes).most_common(1)[0][1] / len(ds))
        modal_canon.append(Counter(canons).most_common(1)[0][1] / len(ds))
        distinct.append(len(set(canons)))
        for i in range(len(ds)):
            for j in range(i):
                pairs += 1
                same_count += counts[i] == counts[j]
                same_code += codes[i] == codes[j]
                same_canon += canons[i] == canons[j]
print("\n2. two drawers of one character agree on: the number of strokes %.1f%%; the code as drawn %.1f%%; the code with order and direction forgotten %.1f%%" % (
    100 * same_count / pairs, 100 * same_code / pairs, 100 * same_canon / pairs))
print("   the commonest value among a character's 20 drawers covers: stroke count %.0f%%, code as drawn %.0f%%, code forgotten %.0f%%; distinct forgotten codes for a character: mean %.1f of 20" % (
    100 * mean(modal_count), 100 * mean(modal_code), 100 * mean(modal_canon), mean(distinct)))

# --- 3. reuse of stroke codes across characters
stroke_codes = Counter()
chars_of = defaultdict(set)
for a, c, d, st in drawings:
    for s in st:
        code = stroke_code(s)[0]
        code = min(code, reverse_code(code))
        stroke_codes[code] += 1
        chars_of[code].add((a, c))
total = sum(stroke_codes.values())
ranked = stroke_codes.most_common()
acc, k50, k90 = 0, None, None
for k, (code, n) in enumerate(ranked, 1):
    acc += n
    if k50 is None and acc >= 0.5 * total:
        k50 = k
    if k90 is None and acc >= 0.9 * total:
        k90 = k
entropy = -sum(n / total * math.log2(n / total) for n in stroke_codes.values())
print("\n3. %d strokes, %d distinct stroke codes; %d codes cover half of all strokes and %d cover 90%%; entropy %.1f bits a stroke" % (
    total, len(ranked), k50, k90, entropy))
print("   the commonest: " + ", ".join("%s (%.1f%%, in %d characters)" % (c, 100 * n / total, len(chars_of[c])) for c, n in ranked[:8]))

# --- 4. one-shot classification within an alphabet
rng = random.Random(20261206)
errors = defaultdict(list)
for a in data:
    chars = sorted(data[a])
    for run in range(4):
        twenty = rng.sample(chars, min(20, len(chars)))
        drawers = sorted(set.intersection(*[set(data[a][c]) for c in twenty]))
        d_train, d_test = rng.sample(drawers, 2)
        train = [(c, data[a][c][d_train]) for c in twenty]
        test = [(c, data[a][c][d_test]) for c in twenty]
        tr_code = [canonical_code(s) for _, s in train]
        tr_raw = [drawing_code(s) for _, s in train]
        tr_cloud = [cloud(s) for _, s in train]
        wrong = Counter()
        for c, s in test:
            code, raw, cl = canonical_code(s), drawing_code(s), cloud(s)
            d_code = [edit(code, t) / max(len(code), len(t), 1) for t in tr_code]
            d_raw = [edit(raw, t) / max(len(raw), len(t), 1) for t in tr_raw]
            d_geo = [mhd(cl, t) for t in tr_cloud]
            pick = lambda ds: twenty[min(range(len(ds)), key=lambda k: ds[k])]
            wrong["code, as drawn"] += pick(d_raw) != c
            wrong["code, order and direction forgotten"] += pick(d_code) != c
            wrong["geometry alone (modified Hausdorff on points)"] += pick(d_geo) != c
            # the code first, geometry among the 5 nearest by code
            near = sorted(range(len(d_code)), key=lambda k: d_code[k])[:5]
            wrong["code to choose 5, then geometry"] += twenty[min(near, key=lambda k: d_geo[k])] != c
            scale_c, scale_g = max(d_code) or 1, max(d_geo) or 1
            both = [dc / scale_c + dg / scale_g for dc, dg in zip(d_code, d_geo)]
            wrong["code and geometry added"] += pick(both) != c
        for key, n in wrong.items():
            errors[key].append(n / len(test))
        for key in list(errors):
            if key not in wrong:
                errors[key].append(0.0)
print("\n4. one-shot %d-way classification within an alphabet, %d runs (4 for each alphabet), error:" % (
    20, len(next(iter(errors.values())))))
for key, values in errors.items():
    print("   %-48s %.1f%%" % (key, 100 * mean(values)))
