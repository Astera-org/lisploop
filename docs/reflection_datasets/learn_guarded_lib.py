#!/usr/bin/env python3
"""Mine guarded reusable sub-programs from accepted solutions on a training split.

Unlike naive `ladder=1` (which dumps every accepted root program unconditionally into `*library*`,
regressing LF250 92->56 and EC-list 150->122 due to branching bloat), this script:
  1. Extracts closed unary (:seq :int)->(:seq :int) and (:seq :int)->:int sub-programs of 4..14 AST
     nodes from accepted programs on a training split, normalizing task parameter names to x0.
  2. Keeps at most KEEP abstractions that occur across >= 2 distinct training tasks (ranked by
     mdl_savings = (tasks_count - 1) * (ast_nodes - 2)).
  3. Assigns each kept abstraction a structural guard (:scalar, :subseq, :same-len, :shrink-len, :any)
     inferred directly from its operator root (`gather`/`where` -> :subseq, `scan` -> :same-len,
     `fold`/`length`/`at` -> :scalar) so it only enters `*library*` on tasks whose rows satisfy
     that guard.

    python3 -I learn_guarded_lib.py OUT.sexp KEEP TRAIN-OUT.txt ...
"""
import re
import sys
from collections import defaultdict


def parse_sexp(text):
    toks = re.findall(r"\(|\)|[^\s()]+", text)
    pos = 0

    def walk():
        nonlocal pos
        t = toks[pos]
        pos += 1
        if t == "(":
            items = []
            while toks[pos] != ")":
                items.append(walk())
            pos += 1
            return items
        return t

    return walk() if toks else None


def to_sexp(t):
    if isinstance(t, str):
        return t
    return "(" + " ".join(to_sexp(x) for x in t) + ")"


def ast_size(t):
    if isinstance(t, str):
        return 1
    if t and t[0] == "lambda":
        return ast_size(t[2])
    return 1 + sum(ast_size(x) for x in t[1:])


def free_vars(t, bound=frozenset()):
    if isinstance(t, str):
        if t in bound or re.fullmatch(r"-?\d+|t|nil", t):
            return set()
        if re.fullmatch(r"(x\d+|xs|ys|v\d+)", t):
            return {t}
        return set()
    if not t:
        return set()
    if t[0] == "lambda":
        b2 = bound | set(t[1])
        return free_vars(t[2], b2)
    out = set()
    for a in t[1:]:
        out |= free_vars(a, bound)
    return out


def infer_ret_and_guard(t):
    if not isinstance(t, list) or not t:
        return None, None
    op = t[0]
    if op == "gather":
        return "(:seq :int)", ":subseq"
    if op == "scan":
        return "(:seq :int)", ":same-len"
    if op == "tabulate":
        # Reject boolean element bodies (< or =) since signature is (:seq :int)
        if isinstance(t[2], list) and len(t[2]) == 3 and isinstance(t[2][2], list) and t[2][2] and t[2][2][0] in ("<", "="):
            return None, None
        if t[1] == ["length", "x0"]:
            return "(:seq :int)", ":same-len"
        return "(:seq :int)", ":any"
    if op in ("fold", "length", "at", "+", "-", "*", "/", "mod"):
        return ":int", ":scalar"
    if op == "try":
        r, _ = infer_ret_and_guard(t[1])
        return (r or ":int"), (":scalar" if (r or ":int") == ":int" else ":any")
    return None, None


def rename_var(t, src, dst):
    if isinstance(t, str):
        return dst if t == src else t
    return [rename_var(x, src, dst) for x in t]


def uses_x0_as_int_seq_only(t):
    """Ensure every reference to x0 sits in a (:seq :int) position and no boolean-seq ops appear."""
    if isinstance(t, str):
        return t != "x0"
    if not t:
        return False
    op = t[0]
    if op == "lambda":
        return uses_x0_as_int_seq_only(t[2])
    if op == "length":
        return (t[1] == "x0" or uses_x0_as_int_seq_only(t[1]))
    if op == "at":
        seq_ok = (t[1] == "x0" or uses_x0_as_int_seq_only(t[1]))
        return seq_ok and uses_x0_as_int_seq_only(t[2])
    if op == "gather":
        seq_ok = (t[1] == "x0" or uses_x0_as_int_seq_only(t[1]))
        return seq_ok and uses_x0_as_int_seq_only(t[2])
    if op in ("fold", "scan"):
        seq_ok = (t[3] == "x0" or uses_x0_as_int_seq_only(t[3]))
        return uses_x0_as_int_seq_only(t[1]) and uses_x0_as_int_seq_only(t[2]) and seq_ok
    return all(uses_x0_as_int_seq_only(a) for a in t[1:])


def collect_closed_subterms(t, bound, out):
    if not isinstance(t, list) or not t:
        return
    if t[0] == "lambda":
        collect_closed_subterms(t[2], bound | set(t[1]), out)
        return
    # Must have NO free lambda-bound variables (v0, v1, ...), only a single task parameter!
    fvs = free_vars(t, frozenset())
    if len(fvs) == 1:
        v = next(iter(fvs))
        if v not in bound and not v.startswith("v"):
            norm = rename_var(t, v, "x0")
            sz = ast_size(norm)
            ret, guard = infer_ret_and_guard(norm)
            if ret and 4 <= sz <= 14 and uses_x0_as_int_seq_only(norm):
                out.add((to_sexp(norm), ret, guard, sz))
    for a in t[1:]:
        collect_closed_subterms(a, bound, out)


out_path = sys.argv[1]
keep = int(sys.argv[2])
files = sys.argv[3:]

task_hits = defaultdict(set)
meta = {}
accepted = 0

for path in files:
    for line in open(path):
        parts = [p.strip() for p in line.split(" | ")]
        if len(parts) < 3:
            continue
        head = parts[0].split()
        if len(head) < 3 or head[2] not in ("sound", "impostor") or not parts[2]:
            continue
        tname = head[0]
        accepted += 1
        tree = parse_sexp(parts[2])
        found = set()
        collect_closed_subterms(tree, frozenset(), found)
        for text, ret, guard, sz in found:
            task_hits[text].add(tname)
            meta[text] = (ret, guard, sz)

ranked = []
for text, tasks in task_hits.items():
    ret, guard, sz = meta[text]
    if len(tasks) >= 2 and sz >= 5:
        savings = (len(tasks) - 1) * (sz - 2)
        ranked.append((savings, len(tasks), sz, text, ret, guard))
ranked.sort(key=lambda r: (-r[0], -r[1], r[3]))

with open(out_path, "w") as out:
    out.write(f";;; Guarded reusable abstractions mined from {accepted} accepted programs.\n")
    for k, (sav, n, sz, text, ret, guard) in enumerate(ranked[:keep]):
        out.write(
            f"(:name gw{k:02d} :params ((x0 (:seq :int))) :returns {ret} "
            f":program {text} :guard {guard} :origin :learned :note \"tasks {n}, size {sz}, sav {sav}\")\n"
        )

print(f"{accepted} accepted programs -> {len(ranked)} recurring abstractions, {min(keep, len(ranked))} kept -> {out_path}")
for sav, n, sz, text, ret, guard in ranked[:8]:
    print(f"   {n:3d} tasks (size {sz:2d}, guard {guard:10s}): {text}")
