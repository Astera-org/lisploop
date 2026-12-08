#!/usr/bin/env bash
# Companion audit & build runner for docs/claim_c_reflection_plan.md.
#
# Usage:
#   bash docs/claim_c_reflection_plan/run.sh [all|cccc|audit|pdf]
#
# Nothing under v2/, baselines/, or docs/datasets/ is modified.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
cd "$ROOT"

MODE="${1:-all}"

case "$MODE" in
  cccc)
    bash "$HERE/cccc_audit.sh"
    ;;
  audit)
    python3 "$HERE/audit_claims.py"
    ;;
  pdf)
    make docs/claim_c_reflection_plan.pdf
    ls -lh docs/claim_c_reflection_plan.pdf
    ;;
  all)
    bash "$HERE/cccc_audit.sh"
    echo ""
    python3 "$HERE/audit_claims.py"
    echo ""
    make docs/claim_c_reflection_plan.pdf
    ls -lh docs/claim_c_reflection_plan.pdf
    ;;
  *)
    echo "Usage: $0 [all|cccc|audit|pdf]" >&2
    exit 2
    ;;
esac
