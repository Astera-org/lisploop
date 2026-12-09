#!/usr/bin/env bash
set -euo pipefail

ROOT="/home/tlh24/lisploop"
P1="$ROOT/docs/claim_c_phase1"
OUT="$ROOT/docs/claim_c_phase2"
SBX="$OUT/_sandbox"

rm -rf "$SBX"
mkdir -p "$SBX/v2/tests" "$SBX/v2/gates/public" "$SBX/v2/gates/results"

if [[ -d "$P1/_sandbox/baselines" ]]; then
  ln -s "$P1/_sandbox/baselines" "$SBX/baselines"
else
  cp -a "$ROOT/baselines" "$SBX/baselines"
  make -C "$SBX/baselines" REPO="$ROOT" x1 x2 x3
fi

cp -a "$ROOT/v2/"*.lisp "$SBX/v2/"
cp -a "$ROOT/v2/Makefile" "$SBX/v2/"
cp -a "$ROOT/v2/tests/"*.lisp "$SBX/v2/tests/"
cp -a "$ROOT/v2/gates/"*.lisp "$SBX/v2/gates/"
cp -a "$ROOT/v2/gates/"*.sexp "$SBX/v2/gates/"
cp -a "$ROOT/v2/gates/"*.py "$SBX/v2/gates/"
cp -a "$ROOT/v2/gates/public/"*.sexp "$SBX/v2/gates/public/"
cp -a "$ROOT/v2/gates/public/SHA256SUMS" "$SBX/v2/gates/public/"
ln -s "$ROOT/v2/gates/results/tasks" "$SBX/v2/gates/results/tasks"

# Layer Phase 1 cleanly onto the sandbox copy
patch -d "$SBX" -p1 < "$P1/phase1.patch"

# Keep a clean Phase-1 snapshot for incremental diffing
cp -a "$SBX/v2" "$SBX/v2_phase1"

echo "Phase 2 sandbox ready at $SBX/v2 (with Phase 1 baseline at $SBX/v2_phase1)"
