#!/usr/bin/env python3
"""Reproducible static & baseline record audit for docs/claim_c_reflection_plan.md.

Verifies:
1. Tracked public benchmark baseline records under v2/gates/public/*-record.sexp
   (sound / impostor / not-determined / unsolved totals + 1D-ARC per-family
   breakdown isolating unsolved floating-object families).
2. The exact smuggling / oracle / closed-macro lines in prior Claim-(c)
   experiment scripts cited in §1.1 Table of docs/claim_c_reflection_plan.md.
"""

from __future__ import annotations

from collections import Counter, defaultdict
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[2]

RECORD_LINE_RE = re.compile(
    r"\(:name\s+(?P<name>\S+)\s+:family\s+(?P<family>\S+)\s+:verdict\s+:(?P<verdict>\S+)\s+:cells\s+(?P<cells>\d+)"
)


def parse_record(path: Path) -> tuple[Counter[str], int, dict[str, Counter[str]]]:
    verdicts: Counter[str] = Counter()
    by_family: dict[str, Counter[str]] = defaultdict(Counter)
    total_cells = 0
    with path.open(encoding="utf-8") as fh:
        for line in fh:
            line = line.strip()
            if not line or line.startswith(";"):
                continue
            m = RECORD_LINE_RE.match(line)
            if not m:
                continue
            v = m.group("verdict")
            fam = m.group("family")
            verdicts[v] += 1
            by_family[fam][v] += 1
            total_cells += int(m.group("cells"))
    return verdicts, total_cells, by_family


def audit_public_records() -> None:
    print("=== 1. Live Public Gate Baselines (v2/gates/public/*-record.sexp) ===")
    pub_dir = ROOT / "v2" / "gates" / "public"
    sets = ["lf250", "eclist", "sygus", "1darc"]
    print(f"{'Dataset':<10} {'Total':>6} {'Sound':>6} {'Impostor':>9} {'NotDet':>7} {'Unsolved':>9} {'Cells (M)':>11}")
    print("-" * 64)
    darc_families: dict[str, Counter[str]] = {}
    for s in sets:
        p = pub_dir / f"{s}-record.sexp"
        if not p.exists():
            print(f"{s:<10} MISSING ({p})")
            continue
        verdicts, cells, by_fam = parse_record(p)
        tot = sum(verdicts.values())
        snd = verdicts["sound"]
        imp = verdicts["impostor"]
        uns = verdicts["unsolved"]
        nd = tot - snd - imp - uns
        print(f"{s:<10} {tot:>6d} {snd:>6d} {imp:>9d} {nd:>7d} {uns:>9d} {cells / 1e6:>11.1f}")
        if s == "1darc":
            darc_families = by_fam

    if darc_families:
        print("\n=== 2. 1D-ARC Per-Family Breakdown (18 families x 50 tasks) ===")
        print(f"{'Family':<26} {'Sound':>6} {'Impostor':>9} {'NotDet':>7} {'Unsolved':>9}")
        print("-" * 61)
        zero_fams = 0
        le1_fams = 0
        for fam in sorted(darc_families):
            c = darc_families[fam]
            tot = sum(c.values())
            snd = c["sound"]
            imp = c["impostor"]
            uns = c["unsolved"]
            nd = tot - snd - imp - uns
            if snd == 0:
                zero_fams += 1
            if snd <= 1:
                le1_fams += 1
            print(f"{fam:<26} {snd:>6d} {imp:>9d} {nd:>7d} {uns:>9d}")
        print(f"\nFamilies with 0/50 sound: {zero_fams}/18; families with <=1/50 sound: {le1_fams}/18.")


SMUGGLING_CHECKS: list[tuple[str, str, str]] = [
    (
        "§1.1 Row 1 (hardcoded Python op->guard rules & closed 0-hole unary subterms)",
        "docs/reflection_datasets/learn_guarded_lib.py",
        r"def infer_ret_and_guard\(",
    ),
    (
        "§1.1 Row 3 (hand-coded l-term / r-term landmarks in Exp A2)",
        "docs/topological_synthesis/exp_dual_topology.lisp",
        r"\(l-term\s+\(app\s+'try",
    ),
    (
        "§1.1 Row 3 (hand-coded d_box quadratic SDF & xs[L+R-i] in Exp A2b)",
        "docs/topological_synthesis/exp_1darc_sdf.lisp",
        r"\(dbox-full\s+\(app\s+'\*",
    ),
    (
        "§1.1 Row 6 (oracle answer depth `for rem = (- depth sz)` in Exp C2)",
        "docs/topological_synthesis/exp_cdcl_and_proxy.lisp",
        r"for\s+rem\s+=\s+\(-\s+depth\s+sz\)",
    ),
]


def audit_smuggling_citations() -> int:
    print("\n=== 3. §1.1 Script Audit Citations (Smuggling & Oracle Locators) ===")
    failures = 0
    for label, rel_path, pattern in SMUGGLING_CHECKS:
        path = ROOT / rel_path
        if not path.exists():
            print(f"[MISSING] {rel_path}")
            failures += 1
            continue
        rx = re.compile(pattern)
        hits: list[tuple[int, str]] = []
        with path.open(encoding="utf-8") as fh:
            for lineno, line in enumerate(fh, 1):
                if rx.search(line):
                    hits.append((lineno, line.strip()))
        if not hits:
            print(f"[NOT FOUND] {label} in {rel_path} (pattern: {pattern})")
            failures += 1
        else:
            lineno, snippet = hits[0]
            print(f"[VERIFIED] {label}")
            print(f"           {rel_path}:{lineno}: {snippet}")
    return failures


def main() -> int:
    audit_public_records()
    failures = audit_smuggling_citations()
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
