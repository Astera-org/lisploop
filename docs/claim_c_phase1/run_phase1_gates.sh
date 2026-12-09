#!/usr/bin/env bash
set -euo pipefail

ROOT="/home/tlh24/lisploop"
OUT="$ROOT/docs/claim_c_phase1"
SBX="$OUT/_sandbox/v2"
RES="$OUT/results"
JOBS="${1:-8}"

mkdir -p "$RES"

echo "=== [0] Current Machine Load (Polite Parallelism: JOBS=$JOBS) ==="
uptime
free -h

echo ""
echo "=== [1] Unit & Contract Tests (100 tests: 97 base + 3 Phase 1) ==="
sbcl --noinform --script "$SBX/tests/run.lisp" | tee "$RES/tests.txt"

echo ""
echo "=== [2] Gate X1 (Classes & Collision Laws) ==="
(cd "$SBX" && sbcl --noinform --dynamic-space-size 4000 --script gates/x1.lisp) | tee "$RES/x1.txt"

echo ""
echo "=== [3] Gate X2 (Table-Based Reorientation) ==="
(cd "$SBX" && sbcl --noinform --dynamic-space-size 4000 --script gates/x2.lisp) | tee "$RES/x2.txt"

echo ""
echo "=== [4] Gate X3 (16-Spec Ladder --- Checking 0 Impostors Restored) ==="
(cd "$SBX" && sbcl --noinform --dynamic-space-size 8000 --script gates/x3.lisp quick) | tee "$RES/x3.txt"

echo ""
echo "=== [5] Public Benchmarks (1,476 tasks: LF250, DreamCoder, SyGuS, 1D-ARC) --- Phase 1 ==="
(cd "$SBX" && sbcl --noinform --dynamic-space-size 4000 --script gates/public.lisp jobs="$JOBS" label=phase1) | tee "$RES/public-phase1.txt" || true

echo ""
echo "=== [6] Strict Baseline Reference on LF250 & DreamCoder (*use-size-order* t, *use-determined* nil) ==="
(cd "$SBX" && sbcl --noinform --dynamic-space-size 4000 --script gates/public.lisp lf250 eclist jobs="$JOBS" label=strict-nodet with='(setf *use-size-order* t *use-determined* nil)') | tee "$RES/public-strict-nodet.txt" || true

echo ""
echo "=== [7] X4 Suite (Clean 8-Row Floor vs. Phase 1 Unified Ledger, Noisy 32-Row Floor vs. Phase 1, Clean 32-Row Ceiling) ==="
: > "$RES/x4-summary.txt"
for mode in clean8-floor clean8-p1 clean8-arm6-floor clean8-arm6 noisy32-floor noisy32-p1 clean32-p1; do
  sbcl --noinform --dynamic-space-size 4000 --script "$OUT/x4_suite.lisp" mode="$mode" jobs="$JOBS" out="$RES/x4-$mode" | tee -a "$RES/x4-summary.txt"
done

echo ""
echo "=== [8] 1D-ARC Determined-Index Subproblem Waste Audit (Guard Off vs. Phase 1 Guard On) ==="
: > "$RES/det1d-audit.txt"
sbcl --noinform --dynamic-space-size 4000 --script "$OUT/audit_1darc_det.lisp" guard=0 jobs="$JOBS" out="$RES/det1d-off" | tee -a "$RES/det1d-audit.txt"
sbcl --noinform --dynamic-space-size 4000 --script "$OUT/audit_1darc_det.lisp" guard=1 jobs="$JOBS" out="$RES/det1d-on" | tee -a "$RES/det1d-audit.txt"

echo ""
echo "=== ALL PHASE 1 RUNS COMPLETE ==="
