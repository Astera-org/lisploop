#!/usr/bin/env bash
set -euo pipefail

ROOT="/home/tlh24/lisploop"
OUT="$ROOT/docs/claim_c_phase1"
SBX="$OUT/_sandbox"

rm -rf "$SBX"
mkdir -p "$SBX/v2/tests" "$SBX/v2/gates/public" "$SBX/v2/gates/results"

cp -a "$ROOT/baselines" "$SBX/baselines"
make -C "$SBX/baselines" REPO="$ROOT" x1 x2 x3
cp -a "$ROOT/v2/"*.lisp "$SBX/v2/"
cp -a "$ROOT/v2/Makefile" "$SBX/v2/"
cp -a "$ROOT/v2/tests/"*.lisp "$SBX/v2/tests/"
cp -a "$ROOT/v2/gates/"*.lisp "$SBX/v2/gates/"
cp -a "$ROOT/v2/gates/"*.sexp "$SBX/v2/gates/"
cp -a "$ROOT/v2/gates/"*.py "$SBX/v2/gates/"
cp -a "$ROOT/v2/gates/public/"*.sexp "$SBX/v2/gates/public/"
cp -a "$ROOT/v2/gates/public/SHA256SUMS" "$SBX/v2/gates/public/"
ln -s "$ROOT/v2/gates/results/tasks" "$SBX/v2/gates/results/tasks"

echo "Sandbox ready at $SBX/v2"
