#!/usr/bin/env bash
set -euo pipefail

ROOT="/home/tlh24/lisploop"
OUT="$ROOT/docs/claim_c_phase2"
SBX="$OUT/_sandbox"

cp -a "$SBX/v2/tests/phase2.lisp" "$OUT/test-phase2.lisp"

# 1. Incremental patch (Phase 2 delta on top of Phase 1)
{
  for f in reorient.lisp law.lisp synth.lisp tests/run.lisp; do
    diff -u "$SBX/v2_phase1/$f" "$SBX/v2/$f" --label "a/v2/$f" --label "b/v2/$f" || true
  done
  diff -uN /dev/null "$SBX/v2/tests/phase2.lisp" --label "a/v2/tests/phase2.lisp" --label "b/v2/tests/phase2.lisp" || true
} > "$OUT/phase2-incremental.patch"

# 2. Cumulative patch (Phase 1 + Phase 2 directly against unmodified v2/)
{
  for f in record.lisp reorient.lisp law.lisp synth.lisp task.lisp tests/run.lisp; do
    diff -u "$ROOT/v2/$f" "$SBX/v2/$f" --label "a/v2/$f" --label "b/v2/$f" || true
  done
  diff -uN /dev/null "$SBX/v2/tests/phase1.lisp" --label "a/v2/tests/phase1.lisp" --label "b/v2/tests/phase1.lisp" || true
  diff -uN /dev/null "$SBX/v2/tests/phase2.lisp" --label "a/v2/tests/phase2.lisp" --label "b/v2/tests/phase2.lisp" || true
} > "$OUT/phase2-cumulative.patch"

echo "Generated phase2-incremental.patch ($(wc -l < "$OUT/phase2-incremental.patch") lines) and phase2-cumulative.patch ($(wc -l < "$OUT/phase2-cumulative.patch") lines)"
