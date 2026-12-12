#!/bin/bash
# Instruments of docs/x7_audit.md. Freezes a snapshot of REV (default bbdb48c) in a scratch
# directory, puts the patched harness and the other instruments beside the gate, and runs the named
# runs. Nothing is written to v2/. Cells are deterministic: the tables in out/ should come back
# exactly.
#
#   docs/x7_audit/run.sh r1            # the gate and four component arms, all five suites (about 25 minutes on 16 jobs)
#   docs/x7_audit/run.sh r2 r3 r7      # lifted: placebos and constants; cluster folds
#   docs/x7_audit/run.sh r9 r13 r16    # 1D-ARC: the five landmarks through each reader
#   docs/x7_audit/run.sh oracle        # cells by route
#   WORK=/some/dir JOBS=16 REV=bbdb48c docs/x7_audit/run.sh ...
#
# The task files are not in git: run `make -C v2 x7-tasks public-tasks tasks` once in the live
# tree; they are copied from v2/gates/results/tasks into the snapshot. The stage-1 file of Phase 3
# is taken from git with the snapshot; without it the gate falls back to its built-in stage 1.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
REV=${REV:-bbdb48c}
WORK=${WORK:-${TMPDIR:-/tmp}/x7_audit-$REV}
JOBS=${JOBS:-16}
SNAP=$WORK/snap
OUT=$WORK/out
SB="sbcl --noinform --dynamic-space-size 6000 --script"

if [ ! -d "$SNAP/v2" ]; then
  mkdir -p "$SNAP"
  git -C "$ROOT" archive "$REV" v2 measure_complexity.sh docs/claim_c_phase3/data/charts-stage1.sexp | tar -x -C "$SNAP"
  mkdir -p "$SNAP/v2/gates/results"
  cp -r "$ROOT/v2/gates/results/tasks" "$SNAP/v2/gates/results/"
  cp "$SNAP/v2/gates/x7.lisp" "$SNAP/v2/gates/x7a.lisp"
  patch -s "$SNAP/v2/gates/x7a.lisp" < "$HERE/x7_harness.diff"
  cp "$HERE/oracle.lisp" "$HERE/famcheck.lisp" "$SNAP/v2/gates/"
fi
mkdir -p "$OUT"

x7 () {  # x7 TAG SUITES ARMS   (environment switches are read from the caller)
  local tag=$1 suites=$2 arms=$3
  mkdir -p "$OUT/$tag/rows" "$OUT/$tag/work"
  (cd "$SNAP/v2" && X7A_ROWS=$OUT/$tag/rows X7A_KEEP=1 X7A_WORK=$OUT/$tag/work \
     $SB gates/x7a.lisp $suites jobs=$JOBS arms=$arms > "$OUT/$tag.log" 2>&1) || true   # the gate's own verdict fails on a subset of arms
  sed -n '/^SUITE/p;/^Stage-1/p;/^arm/,/^Elapsed/p' "$OUT/$tag.log" | tee "$OUT/$tag.txt"
}

seed_file () {  # seed_file N : the lifted task file with rows redrawn from another seed
  local d=$WORK/gen/s$1
  if [ ! -f "$d/x7-lifted.sexp" ]; then
    mkdir -p "$d"
    sed "s/20261211/7700${1}11/g; s/20261212/7700${1}12/g" "$SNAP/v2/gates/make-x7-tasks.py" > "$WORK/gen/make-s$1.py"
    python3 -I "$WORK/gen/make-s$1.py" "$d" > /dev/null
  fi
  echo "$d/x7-lifted.sexp"
}

family () {  # family TAG ARM : the family column of 1D-ARC for a kept rows file (programs may call LM1..)
  local snap; snap=$(ls "$OUT/$1/work/"1darc-xfer-*-f0.snap.sexp | head -1)
  (cd "$SNAP/v2" && sbcl --noinform --dynamic-space-size 4000 --script gates/famcheck.lisp \
     rows="$OUT/$1/rows/1darc-xfer-$2.rows.sexp" snap="$snap" | tail -12)
}

LIFTED=cold-p4,replay,op-order,route-policy,counts-all,readings,placebo-first,placebo-len,struct-noreplay,struct-placebo-first,full
OUTSIDE="1darc-xfer eclist lf250 lifted"

for what in "$@"; do
  case $what in
    r1)  x7 r1 "" cold-p1,cold-p4,memo,replay,replay+memo,op-order,name-price,route-policy,counts-all,struct-noreplay,full-nominton,full,readings,skeletons,struct-only,struct-nominton ;;
    r2)  x7 r2 lifted cold-p4,readings,lm-only,paths-only,placebo-len,placebo-first,lm-lib,struct-noreplay,struct-placebo,struct-lm-lib,full ;;
    r3)  X7A_CLUSTERS=1 x7 r3 lifted $LIFTED ;;
    r4)  X7A_LIFTED=$(seed_file 1) x7 r4 lifted $LIFTED ;;
    r5)  X7A_LIFTED=$(seed_file 2) x7 r5 lifted $LIFTED ;;
    r6)  x7 r6 lifted cold-p4,struct-placebo-first,struct-noreplay ;;
    r7)  x7 r7 lifted cold-p4,const-8,const-12,const-24,op-order,route-policy,counts-all ;;
    r8)  x7 r8 "eclist lf250" cold-p4,const-8,const-12,const-24,route-policy,readings,lm-only,paths-only,placebo-first,lm-lib ;;
    r9)  x7 r9 1darc-xfer cold-p4,lm-only,paths-only,placebo-first,lm-lib,const-12
         family r9 lm-lib ;;
    r10) X7A_S1_FALLBACK=1 x7 r10 1darc-xfer cold-p4,readings,struct-nominton,full ;;
    r11) X7A_LF_FAMILY=1 x7 r11 lf250 cold-p4,route-policy,readings,lm-only,placebo-first,struct-nominton,full-nominton,full ;;
    r12) X7A_NOPF=1 x7 r12-nopf  "lifted eclist lf250 1darc-xfer" cold-p4
         X7A_MCE=8  x7 r12-mce8  "lifted eclist lf250 1darc-xfer" cold-p4
         X7A_MCE=32 x7 r12-mce32 "lifted eclist lf250 1darc-xfer" cold-p4 ;;
    r13) x7 r13 1darc-xfer cold-p4,placebo-lib,lm-both
         family r13 lm-both ;;
    r14) X7A_FREE_COLUMNS=1 x7 r14 "$OUTSIDE" cold-p4,lm-col,placebo-col ;;
    r15) X7A_MCE=8  x7 r15-mce8  1darc-xfer cold-p4,readings
         X7A_MCE=32 x7 r15-mce32 1darc-xfer cold-p4,readings ;;
    r16) x7 r16 "$OUTSIDE" cold-p4,lm-col,placebo-col,lm-lib-vocab
         family r16 lm-lib-vocab
         for s in 1darc-xfer eclist lf250; do
           python3 "$HERE/mutual.py" "$OUT/r16/rows" $s cold-p4 lm-col placebo-col lm-lib-vocab
         done
         python3 "$HERE/dovetail.py" "$OUT/r16/rows" 1darc-xfer cold-p4 lm-col 20000000 0.5 0.2
         python3 "$HERE/dovetail.py" "$OUT/r16/rows" eclist cold-p4 lm-col 50000000 0.5 0.2
         python3 "$HERE/dovetail.py" "$OUT/r16/rows" lf250 cold-p4 lm-col 50000000 0.5 0.2 ;;
    r17) x7 r17 eclist cold-p4,lm-lib,lm-lib-vocab,lm-lib-wake ;;
    oracle)
         mkdir -p "$OUT/oracle"
         for suite in lifted eclist lf250 1darc; do
           seq 0 11 | (cd "$SNAP/v2" && xargs -P 12 -I{} sbcl --noinform --dynamic-space-size 5000 --script gates/oracle.lisp \
              suite=$suite shard={}/12 out=$OUT/oracle/$suite.part{}.sexp)
           cat "$OUT"/oracle/$suite.part*.sexp > "$OUT/oracle/$suite.all.sexp"; rm "$OUT"/oracle/$suite.part*.sexp
         done
         python3 "$HERE/oracle_tab.py" "$OUT"/oracle/*.all.sexp ;;
    x4)  (cd "$SNAP/v2" && sbcl --noinform --dynamic-space-size 20000 --script gates/x4.lisp early tentative wake > "$OUT/x4.txt" 2>&1)
         grep -E "^arm|^held out" "$OUT/x4.txt" ;;
    vocab) for rev in d480ac7 "$REV"; do
             mkdir -p "$WORK/vocab-$rev" && git -C "$ROOT" archive "$rev" v2 | tar -x -C "$WORK/vocab-$rev"
             echo "$rev:"; (cd "$WORK/vocab-$rev/v2" && sbcl --noinform --script "$HERE/dbg_vocab.lisp" "$WORK/vocab-$rev/v2/" 2>&1 | tail -1)
           done ;;
    cc)  mkdir -p "$WORK/prev" && git -C "$ROOT" archive "${OLD:-d480ac7}" v2 | tar -x -C "$WORK/prev"
         python3 "$HERE/cc_x7.py" "$WORK/prev/v2" "$SNAP/v2" ;;
    overlap) python3 "$HERE/lifted_overlap.py" "$SNAP/v2/gates/make-x7-tasks.py" ;;
    tests) (cd "$SNAP/v2" && sbcl --noinform --script tests/run.lisp | tail -3) ;;
    *) echo "unknown run: $what" >&2; exit 2 ;;
  esac
done
