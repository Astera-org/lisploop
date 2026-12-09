#!/usr/bin/env bash
set -euo pipefail

ROOT="/home/tlh24/lisploop"
OUT="$ROOT/docs/claim_c_phase2"

echo "=== [1] Generating Phase 2 patches (incremental & cumulative) ==="
bash "$OUT/make_patch.sh"

echo ""
echo "=== [2] Dry-run testing phase2-cumulative.patch against unmodified v2/ ==="
patch -d "$ROOT" --dry-run -p1 < "$OUT/phase2-cumulative.patch"

echo ""
echo "=== [3] Verifying standalone runtime overlay.lisp over unmodified v2/ (103 tests) ==="
sbcl --noinform --script "$OUT/verify_overlay.lisp"

echo ""
echo "=== [4] Generating synthetic ceiling datasets (serial.sexp, spectral.sexp, fixtures) ==="
python3 "$OUT/make_serial.py" "$OUT/data"
python3 "$OUT/make_spectral.py" "$OUT/data"
ls -lh "$OUT/data"

echo ""
echo "=== [5] Confirming zero modifications to v2/ and baselines/ ==="
git -C "$ROOT" status --short v2 baselines
