#!/usr/bin/env bash
# Rebuild every measurement of this directory. The kernel under v2/ is read and never written.
# About 30 minutes on 32 cores; each group below starts at most 30 SBCL processes of up to
# 12 GB each (they use far less). Results go to out/, which holds the run of 6 December 2026:
# cells are deterministic, so a rebuild should give the same counts and cells line for line.
#
#   bash rebuild.sh            everything
#   bash rebuild.sh x4|depth|latent|factor|lists|oeis|omniglot|structure
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
DATA="${DATA:-$HERE/data}"
export OUT="${OUT:-$HERE/out}"
T="$ROOT/v2/gates/results/tasks/battery.sexp"
run() { "$HERE/run.sh" "$@"; }
want() { [[ "${1}" == "${TARGET}" || "${TARGET}" == all ]]; }
TARGET="${1:-all}"
cd "$HERE"
[ -f "$T" ] || make -C "$ROOT/v2" tasks
mkdir -p "$OUT" "$DATA/deep" "$DATA/latent" "$DATA/factor"

if want x4; then          # the battery of X4 under four scopes, with more rows, and with one wrong cell
  run x4-all 3 tasks=$T filter=x4held scope=all &
  run x4-only-used 2 tasks=$T filter=x4held scope=only-used &
  run x4-none 8 tasks=$T filter=x4held scope=none &
  run x4-minus-used 8 tasks=$T filter=x4held scope=minus-used &
  run x4-counts 3 tasks=$T filter=x4counts scope=all &
  wait
  run x4-rows32 3 tasks=$T filter=x4held extra-rows=24 &
  run x4-rows72 3 tasks=$T filter=x4held extra-rows=64 &
  run x4-noise1 3 tasks=$T filter=x4held noise=1 &
  run x4-rows32-noise1 3 tasks=$T filter=x4held extra-rows=24 noise=1 &
  wait
fi

if want depth; then       # random compositions of exactly 2 to 8 functions
  python3 make_deep.py "$DATA/deep" 60
  for k in 2 3 4 5 6 7 8; do run deep-$k 2 tasks=$DATA/deep/deep-$k.sexp & done; wait
  for k in 4 5 6; do run deep-$k-500M 8 tasks=$DATA/deep/deep-$k.sexp budget=500000000 & done; wait
fi

if want latent; then      # a hidden library of 24 macros: floor, oracle, and a plain learner
  python3 make_latent.py "$DATA/latent"
  L=$DATA/latent
  run lat-train-floor 4 tasks=$L/latent-train.sexp &
  run lat-held-floor 4 tasks=$L/latent-held.sexp &
  run lat-held-oracle 2 tasks=$L/latent-held.sexp extra-library=$L/latent-macros.sexp &
  run lat-held-macros-only 2 tasks=$L/latent-held.sexp scope=none extra-library=$L/latent-macros.sexp &
  wait
  python3 learn_fragments.py $L/learned1.sexp 24 $OUT/lat-train-floor.txt
  run lat-held-learned1 4 tasks=$L/latent-held.sexp extra-library=$L/learned1.sexp &
  run lat-train-learned1 4 tasks=$L/latent-train.sexp extra-library=$L/learned1.sexp &
  wait
  python3 learn_fragments.py $L/learned2.sexp 24 $OUT/lat-train-learned1.txt inline=$L/learned1.sexp
  run lat-held-learned2 4 tasks=$L/latent-held.sexp extra-library=$L/learned2.sexp &
  # the control: the same learner on the battery of X4 (needs out/x4-counts.txt)
  if [ -f "$OUT/x4-counts.txt" ]; then
    python3 learn_fragments.py $L/x4-learned.sexp 24 $OUT/x4-counts.txt
    run x4-held-learned 3 tasks=$T filter=x4held extra-library=$L/x4-learned.sexp &
  fi
  wait
  # a second draw of the macros and the tasks
  mkdir -p "$DATA/latent2"
  python3 make_latent.py "$DATA/latent2" second
  L=$DATA/latent2
  run lat2-train-floor 4 tasks=$L/latent-train.sexp &
  run lat2-held-floor 4 tasks=$L/latent-held.sexp &
  run lat2-held-oracle 2 tasks=$L/latent-held.sexp extra-library=$L/latent-macros.sexp &
  run lat2-held-macros-only 2 tasks=$L/latent-held.sexp scope=none extra-library=$L/latent-macros.sexp &
  wait
  python3 learn_fragments.py $L/learned1.sexp 24 $OUT/lat2-train-floor.txt
  run lat2-held-learned1 4 tasks=$L/latent-held.sexp extra-library=$L/learned1.sexp
fi

if want factor; then     # two parts alone, as a pair, and under zip_add
  python3 make_factor.py "$DATA/factor" 40
  for f in a b tuple zipadd; do run factor-$f 2 tasks=$DATA/factor/factor-$f.sexp & done
  run factor-zipadd-laws 4 tasks=$DATA/factor/factor-zipadd.sexp laws=1 &
  run factor-tuple-laws 2 tasks=$DATA/factor/factor-tuple.sexp laws=1 &
  wait
fi

if want lists; then       # two published list benchmarks, as they are (bash fetch.sh first)
  J=$DATA/listfn/list_function_250-main/json
  mkdir -p $DATA/listfn/trials
  python3 -I lf250_to_sexp.py $J $DATA/listfn/lf250.sexp $DATA/listfn/lf250-programs.txt 8
  python3 -I lf250_trials.py $J $DATA/listfn/trials
  python3 -I eclist_to_sexp.py $DATA/eclist/list_tasks.json $DATA/eclist/eclist.sexp 10
  run lf250-none 4 tasks=$DATA/listfn/lf250.sexp scope=none &
  run lf250-all 4 tasks=$DATA/listfn/lf250.sexp scope=all &
  run eclist-none 3 tasks=$DATA/eclist/eclist.sexp scope=none &
  run eclist-all 3 tasks=$DATA/eclist/eclist.sexp scope=all &
  run lf250-ladder 1 tasks=$DATA/listfn/lf250.sexp scope=none ladder=1 &
  run eclist-ladder 1 tasks=$DATA/eclist/eclist.sexp scope=none ladder=1 &
  wait
  for g in 01 02 03 04 05 06 07 08 09 10; do
    run lf250-given$g 2 tasks=$DATA/listfn/trials/lf250-given$g.sexp scope=none &
  done; wait
  python3 -I lf250_score.py $DATA/osf $OUT | tee $OUT/lf250-trials.txt
fi

if want oeis; then        # 1,000 OEIS sequences, n -> a(n)
  python3 -I oeis_to_sexp.py $DATA/oeis/stripped.gz $DATA/oeis/oeis-1000.sexp 1000 12
  run oeis-none 12 tasks=$DATA/oeis/oeis-1000.sexp scope=none budget=20000000
fi

if want omniglot; then    # how much of a drawing is a discrete code
  for tol in 3 6 10; do
    python3 -I omniglot_probe.py $DATA/omniglot/strokes_evaluation $tol > $OUT/omniglot-eval-$tol.txt &
  done; wait
fi

if want structure; then   # what there is to learn across the tasks of each set
  cat $DATA/deep/deep-5.sexp $DATA/deep/deep-6.sexp $DATA/deep/deep-7.sexp > $DATA/deep/deep-567.sexp
  cat $DATA/latent/latent-train.sexp $DATA/latent/latent-held.sexp > $DATA/latent/latent-both.sexp
  python3 -I corpus_structure.py \
    "X4 battery (2-4 ops)=seqlib:$T" \
    "random 5-7 ops=seqlib:$DATA/deep/deep-567.sexp" \
    "latent library=seqlib:$DATA/latent/latent-both.sexp" \
    "kernel's 51 answers=library:$ROOT/v2/gates/library.sexp" \
    "List Function 250=sexp:$DATA/listfn/lf250-programs.txt" \
    "ARC-DSL solvers=arcdsl:$DATA/arcdsl/solvers.py" | tee $OUT/corpus-structure.txt
  answers() { awk -F' \\| ' '{split($1,h," "); if (h[3]=="sound" || h[3]=="impostor") print h[1] "\t" $3}' "$@"; }
  python3 -I corpus_structure.py \
    "kernel answers: X4=sexp:"<(answers $OUT/x4-all.txt) \
    "kernel answers: latent=sexp:"<(answers $OUT/lat-held-floor.txt $OUT/lat-train-floor.txt) \
    "kernel answers: LF250=sexp:"<(answers $OUT/lf250-none.txt) \
    "kernel answers: EC list=sexp:"<(answers $OUT/eclist-none.txt) | tee $OUT/corpus-structure-kernel.txt
  # the outermost operator of each sound answer: which route a set's answers come by
  (cd $OUT && python3 "$HERE/route_heads.py" x4-all.txt lat-held-floor.txt lf250-none.txt eclist-none.txt) \
    | tee $OUT/route-heads.txt
fi
