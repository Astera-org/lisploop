#!/usr/bin/env python3
"""wakeplustab.py DIR: markdown tables comparing wake_plus.lisp against leaf, arm6, and wake.lisp
across the four leaf-route library sets (x4, deep, dc, lf), the strict inner-VM word-cost check,
the 3-process timing block on X4, and full all-routes search with the library in scope (ax4, adeep)."""
import sys, os, glob, re, collections

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from summ import load, shards

DIR = sys.argv[1] if len(sys.argv) > 1 else "runs"
SETS = [("x4", "X4 held-out"), ("deep", "Deep"), ("dc", "DreamCoder"), ("lf", "LF250")]
WNAMES = "reads judged slept woken caught caught-cells shrunk shrunk-awake pauses mid-level off audit-missing compared taken".split()
PNAMES = "pre-eval-slept pre-eval-woken pre-cmp-slept pre-cmp-woken table-reads row-label-reads lazy-saved audit-missing".split()

def read_run(prefix, arm):
    files = shards(f"{DIR}/{prefix}-{arm}.[0-9]*.out") or glob.glob(f"{DIR}/{prefix}-{arm}.txt")
    return {t[":name"]: t for t in load(files)} if files else {}

def sum_secs(prefix, arm):
    path = f"{DIR}/{prefix}-{arm}.sum"
    if not os.path.exists(path):
        return None
    vals = [float(m) for m in re.findall(r"; ([0-9.]+) s", open(path).read())]
    return sum(vals) if vals else None

def work(t):
    return t[":cells"] + t.get(":reads", 0)

def sound(t):
    return t[":verdict"] == ":sound"

def prog_str(t):
    p = t.get(":program")
    return p[1] if isinstance(p, tuple) else (p or "")

def counts(d):
    c = collections.Counter(t[":verdict"] for t in d.values())
    return c[":sound"], c[":impostor"], c[":underdetermined"], c[":unsolved"]

LEAF_ARMS = [
    "leaf", "arm6", "p-none",
    "c-handj", "k-handj", "pe-handj", "p-handj",
    "c-kl0", "k-kl0", "pe-kl0", "p-kl0",
    "c-klb", "p-klb", "c-learnedj", "p-learnedj",
]
data = {p: {a: read_run(p, a) for a in LEAF_ARMS} for p, _ in SETS}

def ok(p, arm):
    return bool(data[p]["leaf"]) and bool(data[p][arm]) and len(data[p][arm]) == len(data[p]["leaf"])

def head(first, cols=None, mean=False):
    cols = cols or [n for _, n in SETS]
    extra = " | Mean" if mean else ""
    align = "--:|" * (len(cols) + (1 if mean else 0))
    print(f"\n| {first} | " + " | ".join(cols) + extra + " |")
    print("|:--|" + align)

def both(p, *arms):
    base = data[p]["leaf"]
    return [k for k in base if sound(base[k]) and all(sound(data[p][a][k]) for a in arms)]

def ratio_val(p, arm, ks=None, fn=work):
    if not ok(p, arm):
        return None
    ks = both(p, arm) if ks is None else ks
    if not ks:
        return None
    return sum(fn(data[p][arm][k]) for k in ks) / sum(data[p]["leaf"][k][":cells"] for k in ks)

# 1. Controls
head("Control")
print("| Leaf route: sound / impostors / not determined / unsolved | " +
      " | ".join("%d / %d / %d / %d" % counts(data[p]["leaf"]) for p, _ in SETS if data[p]["leaf"]) + " |")
print("| Leaf route: cells | " +
      " | ".join(f"{sum(t[':cells'] for t in data[p]['leaf'].values()):,}" for p, _ in SETS if data[p]["leaf"]) + " |")
if any(ok(p, "p-none") for p, _ in SETS):
    cells = []
    for p, _ in SETS:
        if not ok(p, "p-none"):
            cells.append("")
        else:
            a, b = data[p]["leaf"], data[p]["p-none"]
            diff = sum(1 for k in a if (a[k][":verdict"], a[k][":cells"], a[k][":program"]) !=
                       (b[k][":verdict"], b[k][":cells"], b[k][":program"]))
            cells.append("every task the same" if diff == 0 else f"{diff} tasks differ")
    print("| wake_plus wrappers with no bank filtered (`p-none`) | " + " | ".join(cells) + " |")

# 2. SoundBoth table with Mean
head("Cells and label reads over the leaf route's cells, tasks sound in both", mean=True)
ARM_ROWS = [
    ("arm6", "Arm 6 (one step, in the kernel)", False),
    ("c-handj", "Post-eval store (`wake.lisp`), hand words", False),
    ("k-handj", "+ Knuth per-row hypergraph DP alone, hand words", False),
    ("pe-handj", "+ pre-eval enumeration & lazy row labels, hand words", False),
    ("p-handj", "**Restored store (`wake_plus.lisp`), hand words**", True),
    ("c-kl0", "Post-eval store (`wake.lisp`), chosen words (`kl0`)", False),
    ("k-kl0", "+ Knuth per-row hypergraph DP alone, chosen words (`kl0`)", False),
    ("pe-kl0", "+ pre-eval enumeration & lazy row labels, chosen words (`kl0`)", False),
    ("p-kl0", "**Restored store (`wake_plus.lisp`), chosen words (`kl0`)**", True),
    ("c-klb", "Post-eval store (`wake.lisp`), chosen words, second seed (`klb`)", False),
    ("p-klb", "Restored store (`wake_plus.lisp`), chosen words, second seed (`klb`)", False),
]
for arm, label, bold in ARM_ROWS:
    if not any(ok(p, arm) for p, _ in SETS):
        continue
    vals = [ratio_val(p, arm) for p, _ in SETS]
    present = [v for v in vals if v is not None]
    m = (sum(present) / len(present)) if len(present) == len(SETS) else None
    fmt = (lambda x: f"**{x:.3f}**" if bold else f"{x:.3f}")
    cells = [fmt(v) if v is not None else "" for v in vals] + ([fmt(m)] if m is not None else [""])
    print(f"| {label} | " + " | ".join(cells) + " |")

# 3. Plain vs Held-ahead breakdown (common sound tasks across leaf, arm6, c-handj, p-handj, c-kl0, p-kl0)
CORE = ["arm6", "c-handj", "p-handj", "c-kl0", "p-kl0"]
if all(all(ok(p, a) for a in CORE) for p, _ in SETS):
    for group_name, is_held in [("Plain compositional answers (no `decode`/`if`)", False),
                                ("Held-ahead answers (`decode`/`if`)", True)]:
        head(f"{group_name}: work over the leaf route (tasks sound in all core arms)")
        sub_ks = {}
        for p, _ in SETS:
            common = both(p, *CORE)
            sub_ks[p] = [k for k in common
                         if (("(tabulate " in prog_str(data[p]["leaf"][k])) or
                             ("(if " in prog_str(data[p]["leaf"][k]))) == is_held]
        print("| Tasks; share of mutually-sound leaf cells | " +
              " | ".join(f"{len(sub_ks[p])}; {sum(data[p]['leaf'][k][':cells'] for k in sub_ks[p]) / max(1, sum(data[p]['leaf'][k][':cells'] for k in both(p, *CORE))):.3f}"
                         for p, _ in SETS) + " |")
        for arm, label in [("arm6", "Arm 6"),
                           ("c-handj", "Post-eval store (`wake.lisp`), hand words"),
                           ("p-handj", "**Restored store (`wake_plus.lisp`), hand words**"),
                           ("c-kl0", "Post-eval store (`wake.lisp`), chosen words"),
                           ("p-kl0", "**Restored store (`wake_plus.lisp`), chosen words**")]:
            print(f"| {label} | " +
                  " | ".join(f"{ratio_val(p, arm, ks=sub_ks[p]):.3f}" if sub_ks[p] else "-" for p, _ in SETS) + " |")

# 4. Whole-set verdicts & work ratio
head("Whole set: sound / impostors; cells and reads over the leaf route's cells")
print("| Leaf route | " + " | ".join("%d / %d; 1.000" % counts(data[p]["leaf"])[:2] for p, _ in SETS) + " |")
for arm, label, bold in ARM_ROWS:
    if not any(ok(p, arm) for p, _ in SETS):
        continue
    cells = []
    for p, _ in SETS:
        if not ok(p, arm):
            cells.append("")
        else:
            s, i, _, _ = counts(data[p][arm])
            r = sum(work(t) for t in data[p][arm].values()) / sum(t[":cells"] for t in data[p]["leaf"].values())
            txt = f"{s} / {i}; {r:.3f}"
            cells.append(f"**{txt}**" if bold else txt)
    print(f"| {label} | " + " | ".join(cells) + " |")

# 5. Program size differences
head("Programs that differ from the leaf route's, of the tasks where both found one")
for arm, label, _ in ARM_ROWS:
    if arm not in ("arm6", "c-handj", "p-handj", "c-kl0", "p-kl0") or not any(ok(p, arm) for p, _ in SETS):
        continue
    cells = []
    for p, _ in SETS:
        if not ok(p, arm):
            cells.append("")
        else:
            a, d = data[p]["leaf"], data[p][arm]
            pb = [k for k in a if isinstance(a[k][":size"], int) and isinstance(d[k][":size"], int)]
            diff = sum(1 for k in pb if a[k][":program"] != d[k][":program"])
            lg = sum(1 for k in pb if d[k][":size"] > a[k][":size"])
            sm = sum(1 for k in pb if d[k][":size"] < a[k][":size"])
            cells.append(f"{diff} of {len(pb)}, {lg} larger, {sm} smaller")
    print(f"| {label} | " + " | ".join(cells) + " |")

# 6. Store telemetry
head("What the restored store did, whole set")
for arm, tag in [("c-handj", "wake.lisp, hand"), ("p-handj", "wake_plus, hand"),
                 ("c-kl0", "wake.lisp, chosen"), ("p-kl0", "wake_plus, chosen")]:
    if not any(ok(p, arm) for p, _ in SETS):
        continue
    agg = {}
    for p, _ in SETS:
        if not ok(p, arm):
            continue
        w = [0] * len(WNAMES)
        pl = [0] * len(PNAMES)
        tot = sum(work(t) for t in data[p][arm].values())
        for t in data[p][arm].values():
            if isinstance(t.get(":wake"), list):
                for idx, v in enumerate(t[":wake"]):
                    w[idx] += v
            if isinstance(t.get(":plus"), list):
                for idx, v in enumerate(t[":plus"]):
                    pl[idx] += v
        agg[p] = (dict(zip(WNAMES, w)), dict(zip(PNAMES, pl)), tot)
    print(f"| {tag}: label reads, share of work (millions) | " +
          " | ".join(f"{agg[p][0]['reads']/agg[p][2]:.3f} ({agg[p][0]['reads']/1e6:.1f}M)" if p in agg else "" for p, _ in SETS) + " |")
    if arm.startswith("p-"):
        print(f"| {tag}: of which word reads; verb-table lookups (millions) | " +
              " | ".join(f"{(agg[p][0]['reads']-agg[p][1]['table-reads'])/1e6:.1f}M; {agg[p][1]['table-reads']/1e6:.1f}M" if p in agg else "" for p, _ in SETS) + " |")
        print(f"| {tag}: candidates slept pre-eval; woken | " +
              " | ".join(f"{agg[p][1]['pre-eval-slept']/1e6:.2f}M; {agg[p][1]['pre-eval-woken']/1e6:.2f}M" if p in agg else "" for p, _ in SETS) + " |")
        print(f"| {tag}: comparisons slept pre-eval; woken | " +
              " | ".join(f"{agg[p][1]['pre-cmp-slept']/1e6:.2f}M; {agg[p][1]['pre-cmp-woken']/1e6:.2f}M" if p in agg else "" for p, _ in SETS) + " |")
        print(f"| {tag}: classes judged; slept share; lazy creation saves | " +
              " | ".join(f"{agg[p][0]['judged']:,}; {agg[p][0]['slept']/max(1,agg[p][0]['judged']):.3f}; {agg[p][1]['lazy-saved']:,}" if p in agg else "" for p, _ in SETS) + " |")

# 7. Strict inner-VM word cost audit
strict_rows = [(p, pn, a, lbl) for p, pn in [("x4", "X4 held-out"), ("deep", "Deep")]
               for a, lbl in [("c-kl0", "wake.lisp (`kl0`, AST-node read charge)"),
                              ("c-kl0-strict", "wake.lisp (`kl0`, inner-VM word cells charged)"),
                              ("p-kl0", "wake_plus (`kl0`, AST-node read charge)"),
                              ("p-kl0-strict", "wake_plus (`kl0`, inner-VM word cells charged)")]
               if read_run(p, a)]
if strict_rows:
    head("Strict inner-VM word-cost audit (`kl0`)",
         cols=["Set", "Sound / Imp / Und / Uns", "Concrete cells", "Word reads", "Whole / Leaf", "SoundBoth / Leaf"])
    for p, pn, a, lbl in strict_rows:
        base = data[p]["leaf"]
        d = read_run(p, a)
        s, i, u, n = counts(d)
        cel = sum(t[":cells"] for t in d.values())
        rds = sum(t.get(":reads", 0) for t in d.values())
        btot = sum(t[":cells"] for t in base.values())
        ks = [k for k in base if sound(base[k]) and sound(d[k])]
        sb = sum(work(d[k]) for k in ks) / sum(base[k][":cells"] for k in ks)
        print(f"| {lbl} | {pn} | {s} / {i} / {u} / {n} | {cel:,} | {rds:,} | {(cel+rds)/btot:.3f} | {sb:.3f} |")

# 8. 3-process timing block on X4
timed_arms = [("t3-leaf", "Leaf route"),
              ("t3-arm6", "Arm 6"),
              ("t3-c-handj", "Post-eval store (`wake.lisp`), hand words"),
              ("t3-p-handj", "**Restored store (`wake_plus.lisp`), hand words**"),
              ("t3-c-kl0", "Post-eval store (`wake.lisp`), chosen words"),
              ("t3-p-kl0", "**Restored store (`wake_plus.lisp`), chosen words**")]
if all(read_run("x4", a) and sum_secs("x4", a) for a, _ in timed_arms):
    base_d = read_run("x4", "t3-leaf")
    base_s = sum_secs("x4", "t3-leaf")
    base_c = sum(t[":cells"] for t in base_d.values())
    head("Time on X4 held-out (3 processes, seconds summed)",
         cols=["Seconds", "Seconds / Leaf", "Work / Leaf"])
    for a, lbl in timed_arms:
        d = read_run("x4", a)
        s = sum_secs("x4", a)
        w = sum(work(t) for t in d.values())
        print(f"| {lbl} | {s:.1f} | {s/base_s:.2f} | {w/base_c:.3f} |")

# 9. Full All-Routes Search WITH Library in Scope (ax4, adeep)
ALL_SETS = [("ax4", "X4 held-out (all routes, library in scope)"),
            ("adeep", "Deep (all routes, library in scope)")]
ALL_ARMS = [("default", "Default search (Arm 2)"),
            ("arm6", "Arm 6 (one step, in the kernel)"),
            ("c-handj", "Post-eval store (`wake.lisp`), hand words"),
            ("p-handj", "**Restored store (`wake_plus.lisp`), hand words**"),
            ("c-kl0", "Post-eval store (`wake.lisp`), chosen words (`kl0`)"),
            ("p-kl0", "**Restored store (`wake_plus.lisp`), chosen words (`kl0`)**")]
adata = {p: {a: read_run(p, a) for a, _ in ALL_ARMS} for p, _ in ALL_SETS}
if any(adata[p]["default"] for p, _ in ALL_SETS):
    head("All-routes search with the 51 library functions in scope",
         cols=["X4: Sound/Imp; Whole; SoundBoth", "Deep: Sound/Imp; Whole; SoundBoth"])
    for a, lbl in ALL_ARMS:
        cells = []
        for p, _ in ALL_SETS:
            base = adata[p]["default"]
            d = adata[p][a]
            if not base or not d or len(d) != len(base):
                cells.append("")
            else:
                s, i, _, _ = counts(d)
                btot = sum(t[":cells"] for t in base.values())
                tot = sum(work(t) for t in d.values())
                ks = [k for k in base if sound(base[k]) and sound(d[k])]
                sb = sum(work(d[k]) for k in ks) / sum(base[k][":cells"] for k in ks)
                cells.append(f"{s} / {i}; {tot/btot:.3f}; {sb:.3f}")
        print(f"| {lbl} | " + " | ".join(cells) + " |")
