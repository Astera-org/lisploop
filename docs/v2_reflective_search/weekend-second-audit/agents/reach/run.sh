#!/bin/bash
# Rerun the reach instrument.
#
#   bash run.sh static   [WORK_V2 [HEAD_V2 [OUT]]]    census, static graph, sizes (about 1 minute)
#   bash run.sh dynamic  [WORK_V2 [HEAD_V2 [OUT]]]    instrumented runs, 4 processes (about 9 minutes)
#   bash run.sh all      [WORK_V2 [HEAD_V2 [OUT]]]    static, dynamic, then checks and sizes again
#
# Nothing is written outside OUT. Existing result files are overwritten; an X5 run folder is never
# reused (gates/x5.lisp refuses a folder that holds a state), so each dynamic run makes new ones.
#
# Steps, each of which can be run alone:
#   scan.lisp   V2/ OUT/work|head   census: OUT/{work,head}-{forms,vars,structs,literals}.tsv
#   graph.lisp  V2/ OUT/            static graph and classes: nodes.tsv cuts.tsv roots.txt
#                                   special-values.tsv specials-read.tsv callee-check.tsv graph-log.txt
#                                   (reads manual-cuts.lisp, the cuts made by hand)
#   dyn.lisp    V2/ OUT.tsv default EVERY-PUBLIC EVERY-BATTERY SETS SECONDS
#   dyn.lisp    V2/ OUT.tsv x5 NEW-RUN-FOLDER/ SECONDS STEPS [INDEX=VALUE ...]
#                                   a counter in every defun; calls per function and phase.
#                                   INDEX is the position in SETTINGS of gates/x5.py (5 transport ...
#                                   22 learn_productions)
#   check_dyn.py OUT                exit 1 if a function ran outside its static class
#   chains.py   OUT                 the edge at which each static-R0 function that did not run leaves
#                                   the functions that ran
#   sizes.py    WORK_V2 HEAD_V2 OUT [DOCS]
#                                   cccc per file, status against HEAD, and the result tables:
#                                   functions.tsv (one row per form: lines, cccc, class, gate, runs)
#                                   switches.tsv (the new variables; CATEGORY in sizes.py is by hand)
#                                   cut-table.tsv structs.tsv files.tsv tables.md
set -u
HERE=$(cd "$(dirname "$0")" && pwd)
S=/tmp/claude-1000/s/059147338321/scratchpad
MODE=${1:-static}
WORK=${2:-$S/work/v2}
HEAD=${3:-$S/head/v2}
OUT=${4:-$HERE/out}
mkdir -p "$OUT"

static() {
  sbcl --noinform --non-interactive --load "$HERE/scan.lisp" -- "$WORK/" "$OUT/work" > "$OUT/scan-work.log" 2>&1
  sbcl --noinform --non-interactive --load "$HERE/scan.lisp" -- "$HEAD/" "$OUT/head" > "$OUT/scan-head.log" 2>&1
  sbcl --noinform --non-interactive --load "$HERE/graph.lisp" -- "$WORK/" "$OUT/" > "$OUT/graph.log" 2>&1
  grep "^R0\|^R2\|^gates\|^edge" "$OUT/graph.log"
}

dyn() {  # NAME then the arguments of dyn.lisp after the output file
  local name=$1; shift
  sbcl --noinform --dynamic-space-size 12000 --non-interactive --load "$HERE/dyn.lisp" -- \
       "$WORK/" "$OUT/dyn-$name.tsv" "$@" > "$OUT/dyn-$name.stdout" 2>&1
}

dynamic() {
  local stamp; stamp=$(date +%Y%m%d-%H%M%S)
  # default solve-task: every public task, every fifth battery task with the 61-function library;
  # no new task after 480 seconds in each process
  dyn default-lf250 default 1 0 lf250 480 &
  dyn default-eclist-sygus default 1 0 eclist,sygus 480 &
  dyn default-1darc default 1 0 1darc 480 &
  dyn default-battery default 1 5 - 480 &
  wait
  # the X5 agenda of `make x5-quick` (seed 1901, panel 6, trial 150000, 260 jobs): flags at 0, then
  # thirteen flags on (transport packed split confirm_model sections relations rank_retries
  # select_inputs open_calls infer_callbacks required_answers nominate_contexts learn_productions)
  dyn x5 x5 "$OUT/x5-run-$stamp-default/" 360 260 &
  dyn x5-options x5 "$OUT/x5-run-$stamp-options/" 360 260 5=1 6=1 12=1 13=1 14=1 15=1 16=1 17=1 18=1 19=1 20=1 21=1 22=1 &
  wait
}

report() {
  python3 -I "$HERE/check_dyn.py" "$OUT"
  python3 -I "$HERE/chains.py" "$OUT" > "$OUT/chains.txt"
  python3 -I "$HERE/sizes.py" "$WORK" "$HEAD" "$OUT" > "$OUT/sizes.stdout" 2>&1
  grep -n "Traceback\|UNCLASSIFIED" "$OUT/sizes.stdout"
  echo "tables: $OUT/tables.md"
}

case "$MODE" in
  static) static; report ;;
  dynamic) dynamic; report ;;
  all) static; dynamic; report ;;
  *) echo "usage: bash run.sh static|dynamic|all [WORK_V2 [HEAD_V2 [OUT]]]"; exit 2 ;;
esac
