#!/usr/bin/env bash
# Re-run the audit against the current checkout. No kernel source patches.
# Run serially for cleaner timing; the original audit overlapped major jobs.
set -uo pipefail
AUDIT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
REPO_DIR=$(cd -- "$AUDIT_DIR/../.." && pwd)
RESULT_DIR=${AUDIT_RESULTS:-"$AUDIT_DIR/rerun"}
mkdir -p "$RESULT_DIR"
cd "$REPO_DIR" || exit 1
run_logged() {
    local label=$1
    shift
    "$@" > "$RESULT_DIR/$label.txt" 2>&1
    local result=$?
    printf '%s\t%s\n' "$label" "$result" >> "$RESULT_DIR/exit-codes.tsv"
    return "$result"
}
{
    git rev-parse HEAD
    git status --short
    sbcl --version
    uname -a
    date -u
} > "$RESULT_DIR/environment.txt"
: > "$RESULT_DIR/exit-codes.tsv"
run_logged tests make -C v2 test
run_logged probes sbcl --noinform --script "$AUDIT_DIR/probes.lisp"
run_logged public make -C v2 public JOBS=8
run_logged laws-size5 sbcl --noinform --dynamic-space-size 4000 --script docs/claim_c_audit/exp_l_laws.lisp v2/gates/common.lisp 5 v2/gates/results/tasks/public v2/gates/public
cd "$REPO_DIR/v2" || exit 1
run_logged x9 sbcl --noinform --dynamic-space-size 8000 --script gates/x9.lisp
run_logged x4-early sbcl --noinform --dynamic-space-size 8000 --script gates/x4.lisp early
cp gates/results/x4-early.txt "$RESULT_DIR/x4-early-tasks.txt"
run_logged x4-wake sbcl --noinform --dynamic-space-size 8000 --script gates/x4.lisp wake
cp gates/results/x4-wake.txt "$RESULT_DIR/x4-wake-tasks.txt"
run_logged x7-4col sbcl --noinform --dynamic-space-size 8000 --script gates/x7.lisp arms=4col jobs=8
printf 'Results: %s\n' "$RESULT_DIR"
# Preserve failures without stopping later independent measurements.
if rg -q $'\t[1-9][0-9]*$' "$RESULT_DIR/exit-codes.tsv"; then exit 1; fi
