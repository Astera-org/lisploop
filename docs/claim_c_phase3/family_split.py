#!/usr/bin/env python3
"""Deterministic within-family and leave-whole-family-out split utility for Claim (c) Phase 3
(claim_c_reflection_plan.md §4.1 Rule 3 & §5 Phase 0.1; claim_c_audit.md §6 Rules 3 & §6.1).

Zero domain terms or AST logic: reads only :name and :family headers from v2 public .sexp task
files and writes reproducible fold assignments (train vs. test task names) or prints fold stats.

Usage:
  python3 docs/claim_c_phase3/family_split.py summary [PUBLIC_TASKS_DIR]
  python3 docs/claim_c_phase3/family_split.py write OUT_DIR [PUBLIC_TASKS_DIR]
"""

import collections
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
DEFAULT_PUBLIC_DIR = ROOT / "v2/gates/results/tasks/public"

NAME_RE = re.compile(r":name\s+([^\s()]+)")
FAM_RE = re.compile(r":family\s+([^\s()]+)")


def read_task_headers(sexp_path: pathlib.Path):
    """Extract ordered (idx, name, family) tuples from a top-level task .sexp file."""
    text = sexp_path.read_text()
    entries = []
    depth = 0
    start = None
    for i, ch in enumerate(text):
        if ch == "(":
            if depth == 0:
                start = i
            depth += 1
        elif ch == ")":
            depth -= 1
            if depth == 0 and start is not None:
                chunk = text[start : i + 1]
                nm = NAME_RE.search(chunk[:400])
                fm = FAM_RE.search(chunk[:400])
                if nm:
                    name = nm.group(1)
                    fam = fm.group(1) if fm else name
                    entries.append((len(entries), name, fam))
                start = None
    if len({fam for _, _, fam in entries}) <= 1 and len(entries) > 1:
        entries = [
            (idx, name, re.sub(r"(-long)?(-repeat)?(-\d+)?$", "", name))
            for idx, name, _ in entries
        ]
    return entries


def within_family_folds(entries, k=2):
    """Stratified within-family k-fold split: within each sorted family, task j goes to fold (j % k).
    Singleton families (size 1) alternate across folds so fold sizes remain balanced."""
    by_fam = collections.defaultdict(list)
    for item in entries:
        by_fam[item[2]].append(item)
    folds = [set() for _ in range(k)]
    singleton_idx = 0
    for fam in sorted(by_fam.keys()):
        members = by_fam[fam]
        if len(members) == 1:
            folds[singleton_idx % k].add(members[0][1])
            singleton_idx += 1
        else:
            for j, (_, name, _) in enumerate(members):
                folds[j % k].add(name)
    return [
        {
            "fold": f,
            "mode": "within-family",
            "train": [name for _, name, _ in entries if name not in folds[f]],
            "test": [name for _, name, _ in entries if name in folds[f]],
        }
        for f in range(k)
    ]


def leave_family_out_folds(entries, k=6):
    """Whole-family holdout k-fold split: every family's tasks stay together in one held-out fold.
    Families are sorted deterministically by (-size, family_name) and assigned greedily to the
    currently smallest fold so task counts stay balanced with zero family leakage."""
    by_fam = collections.defaultdict(list)
    for item in entries:
        by_fam[item[2]].append(item)
    fams_sorted = sorted(by_fam.keys(), key=lambda f: (-len(by_fam[f]), f))
    fold_fams = [[] for _ in range(k)]
    fold_counts = [0] * k
    for fam in fams_sorted:
        target_fold = min(range(k), key=lambda f: (fold_counts[f], f))
        fold_fams[target_fold].append(fam)
        fold_counts[target_fold] += len(by_fam[fam])
    folds = []
    for f in range(k):
        held_fams = set(fold_fams[f])
        folds.append(
            {
                "fold": f,
                "mode": "leave-family-out",
                "held_families": sorted(held_fams),
                "train": [name for _, name, fam in entries if fam not in held_fams],
                "test": [name for _, name, fam in entries if fam in held_fams],
            }
        )
    return folds


def write_sexp_splits(out_dir: pathlib.Path, ds_name: str, splits):
    out_dir.mkdir(parents=True, exist_ok=True)
    mode = splits[0]["mode"]
    out_file = out_dir / f"{ds_name}-{mode}.sexp"
    with out_file.open("w") as f:
        f.write(f";;; Deterministic {mode} folds for {ds_name} ({len(splits)} folds)\n")
        for sp in splits:
            fams_clause = ""
            if "held_families" in sp:
                fams = " ".join(sp["held_families"])
                fams_clause = f"\n :held-families ({fams})"
            train_s = " ".join(sp["train"])
            test_s = " ".join(sp["test"])
            f.write(
                f"(:dataset {ds_name} :mode :{mode} :fold {sp['fold']}{fams_clause}\n"
                f" :train ({train_s})\n"
                f" :test ({test_s}))\n\n"
            )
    return out_file


def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else "summary"
    if cmd == "write":
        out_dir = pathlib.Path(sys.argv[2])
        pub_dir = pathlib.Path(sys.argv[3]) if len(sys.argv) > 3 else DEFAULT_PUBLIC_DIR
    else:
        out_dir = None
        pub_dir = pathlib.Path(sys.argv[2]) if len(sys.argv) > 2 else DEFAULT_PUBLIC_DIR

    specs = [
        ("1darc", 2, 6),   # 18 families -> 6 folds of 3 held-out families (150 tasks/fold)
        ("eclist", 2, 6),  # 56 families -> 2-fold within-family + 6-fold leave-family-out
        ("lf250", 2, 2),   # 250 unique concepts -> 2-fold even/odd split
        ("sygus", 2, 5),   # 109 tasks -> 2-fold within-family + 5-fold leave-family-out
    ]
    for ds, wf_k, lfo_k in specs:
        p = pub_dir / f"{ds}.sexp"
        if not p.exists():
            print(f"Skipping {ds}: {p} not found (run `make -C v2 public-tasks` first)")
            continue
        entries = read_task_headers(p)
        fams = sorted({fam for _, _, fam in entries})
        wf = within_family_folds(entries, k=wf_k)
        lfo = leave_family_out_folds(entries, k=lfo_k)
        print(
            f"{ds:<8} tasks={len(entries):>3}  families={len(fams):>3} | "
            f"within-family ({wf_k}-fold): {[len(s['test']) for s in wf]} | "
            f"leave-family-out ({lfo_k}-fold): {[len(s['test']) for s in lfo]}"
        )
        if out_dir is not None:
            f1 = write_sexp_splits(out_dir, ds, wf)
            f2 = write_sexp_splits(out_dir, ds, lfo)
            print(f"  wrote {f1} and {f2}")


if __name__ == "__main__":
    main()
