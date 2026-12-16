#!/usr/bin/env bash
# Reproduce the out-of-tree experiments of docs/reflection_datasets.md.
# Nothing under v2/ or docs/datasets/ is modified.
#
#   bash docs/reflection_datasets/run.sh WORK_DIR DATA_DIR [all|symbolic|omniglot]
set -euo pipefail

WORK="${1:?give a scratch work dir, e.g. /tmp/rds_work}"
DATA="${2:?give the downloaded data dir}"
STAGE="${3:-all}"

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
DS="$ROOT/docs/datasets"
OUT="$WORK/out"
K0="$WORK/k0/v2"
K1="$WORK/k1/v2"
BAT="$ROOT/v2/gates/results/tasks/battery.sexp"
LIBT="$ROOT/v2/gates/results/tasks/library-tasks.sexp"
SYMT="$ROOT/v2/gates/results/tasks/symmetry.sexp"

mkdir -p "$OUT"

bash "$HERE/rebuild.sh" "$WORK"

if [[ ! -s "$DATA/1darc/1darc-900.sexp" ]] && [[ -d "$DATA/1darc/1D-ARC-main/dataset" ]]; then
  python3 -I "$HERE/1darc_to_sexp.py" "$DATA/1darc/1D-ARC-main/dataset" "$DATA/1darc/1darc-900.sexp"
fi
if [[ ! -s "$DATA/sygus/sygus-strings.sexp" ]] && [[ -d "$DATA/sygus/ec-master/data/sygus" ]]; then
  python3 -I "$HERE/sygus_to_sexp.py" "$DATA/sygus/ec-master/data/sygus" "$DATA/sygus/sygus-strings.sexp"
fi

sharded() {
  local label="$1" n="$2" kdir="$3"
  shift 3
  if [[ -s "$OUT/$label.txt" ]]; then
    return 0
  fi
  local pids=()
  for ((i=0; i<n; i++)); do
    sbcl --noinform --dynamic-space-size 8000 --script "$HERE/bench_ext.lisp" \
      kernel-dir="$kdir" out="$OUT/$label.$i.part" shard="$i/$n" "$@" > "$OUT/$label.$i.sum" 2>&1 &
    pids+=($!)
  done
  local rc=0
  for p in "${pids[@]}"; do wait "$p" || rc=$?; done
  if (( rc != 0 )); then
    echo "ERROR in $label (rc=$rc):" >&2
    cat "$OUT/$label."*.sum >&2 || true
    return "$rc"
  fi
  cat "$OUT/$label."*.part > "$OUT/$label.txt"
  rm -f "$OUT/$label."*.part "$OUT/$label."*.sum
}

summarize() {
  local label="$1"
  echo "=== $label ==="
  python3 -I "$DS/summ.py" "$OUT/$label.txt" | grep -E "^(group|all |5 |7 )"
}

if [[ "$STAGE" == "all" || "$STAGE" == "symbolic" ]]; then
  echo ">>> Wave 1: Regression & Clean Precision Controls (symmetry-held, library-61, clean X4)"
  sharded sym-base 3 "$K0" tasks="$SYMT" filter=symheld scope=none &
  p_s0=$!
  sharded sym-unified 3 "$K1" tasks="$SYMT" filter=symheld scope=none residual-mdl=1 prefix-inv=1 staged=1 det=1 endomap=1 &
  p_s1=$!
  sharded lib61-base 4 "$K0" tasks="$LIBT" scope=none &
  p_l0=$!
  sharded lib61-unified 4 "$K1" tasks="$LIBT" scope=none residual-mdl=1 prefix-inv=1 staged=1 det=1 endomap=1 &
  p_l1=$!
  sharded x4-clean-resmdl 4 "$K1" tasks="$BAT" filter=x4held scope=all residual-mdl=1 &
  p_c1=$!
  sharded x4-clean-prefix 4 "$K1" tasks="$BAT" filter=x4held scope=all prefix-inv=1 &
  p_c2=$!
  sharded x4-clean-unified 4 "$K1" tasks="$BAT" filter=x4held scope=all residual-mdl=1 prefix-inv=1 staged=1 det=1 endomap=1 &
  p_c3=$!
  wait "$p_s0" "$p_s1" "$p_l0" "$p_l1" "$p_c1" "$p_c2" "$p_c3"

  for lbl in sym-base sym-unified lib61-base lib61-unified x4-clean-resmdl x4-clean-prefix x4-clean-unified; do
    summarize "$lbl"
  done

  echo ">>> Wave 2: Surprise 1 Corrections (Noisy X4 & Binary Factorization)"
  sharded x4-noise1-resmdl 4 "$K1" tasks="$BAT" filter=x4held scope=all noise=1 residual-mdl=1 &
  p_n1=$!
  sharded x4-noise1-unified 4 "$K1" tasks="$BAT" filter=x4held scope=all noise=1 residual-mdl=1 prefix-inv=1 staged=1 det=1 endomap=1 &
  p_n2=$!
  sharded x4-rows32-noise1-resmdl 4 "$K1" tasks="$BAT" filter=x4held scope=all extra-rows=24 noise=1 residual-mdl=1 &
  p_n3=$!
  sharded x4-rows32-noise1-unified 4 "$K1" tasks="$BAT" filter=x4held scope=all extra-rows=24 noise=1 residual-mdl=1 prefix-inv=1 staged=1 det=1 endomap=1 &
  p_n4=$!
  sharded factor-zipadd-prefix 3 "$K1" tasks="$DATA/factor/factor-zipadd.sexp" scope=all prefix-inv=1 &
  p_f1=$!
  sharded factor-zipadd-unified 3 "$K1" tasks="$DATA/factor/factor-zipadd.sexp" scope=all residual-mdl=1 prefix-inv=1 staged=1 det=1 endomap=1 &
  p_f2=$!
  sharded factor-concat-base 2 "$K0" tasks="$DATA/factor/factor-concat.sexp" scope=all extra-library="$HERE/concat-lib.sexp" &
  p_f3=$!
  sharded factor-concat-prefix 2 "$K1" tasks="$DATA/factor/factor-concat.sexp" scope=all extra-library="$HERE/concat-lib.sexp" prefix-inv=1 &
  p_f4=$!
  wait "$p_n1" "$p_n2" "$p_n3" "$p_n4" "$p_f1" "$p_f2" "$p_f3" "$p_f4"

  for lbl in x4-noise1-resmdl x4-noise1-unified x4-rows32-noise1-resmdl x4-rows32-noise1-unified \
             factor-zipadd-prefix factor-zipadd-unified factor-concat-base factor-concat-prefix; do
    summarize "$lbl"
  done

  echo ">>> Wave 3a: Surprise 2 Broad Public Benchmarks (LF250, DreamCoder 217, SyGuS 109, 1D-ARC 900)"
  sharded lf250-struct 4 "$K1" tasks="$DATA/listfn/lf250.sexp" scope=none staged=1 det=1 endomap=1 &
  p_lf=$!
  sharded eclist-struct 3 "$K1" tasks="$DATA/eclist/eclist.sexp" scope=none staged=1 det=1 endomap=1 &
  p_ec=$!
  sharded sygus-base 2 "$K0" tasks="$DATA/sygus/sygus-strings.sexp" scope=none budget=20000000 &
  p_sb=$!
  sharded sygus-ladder 1 "$K0" tasks="$DATA/sygus/sygus-strings.sexp" scope=none budget=20000000 ladder=1 &
  p_sl=$!
  sharded sygus-struct 2 "$K1" tasks="$DATA/sygus/sygus-strings.sexp" scope=none budget=20000000 staged=1 det=1 endomap=1 &
  p_ss=$!
  sharded 1darc-base 10 "$K0" tasks="$DATA/1darc/1darc-900.sexp" scope=none budget=20000000 &
  p_a0=$!
  sharded 1darc-detendo 10 "$K1" tasks="$DATA/1darc/1darc-900.sexp" scope=none budget=20000000 det=1 endomap=1 &
  p_a1=$!
  sharded 1darc-struct 10 "$K1" tasks="$DATA/1darc/1darc-900.sexp" scope=none budget=20000000 staged=1 det=1 endomap=1 &
  p_a2=$!
  wait "$p_lf" "$p_ec" "$p_sb" "$p_sl" "$p_ss" "$p_a0" "$p_a1" "$p_a2"

  for lbl in lf250-struct eclist-struct sygus-base sygus-ladder sygus-struct 1darc-base 1darc-detendo 1darc-struct; do
    summarize "$lbl"
  done

  echo ">>> Wave 3b: Zero-Leakage 2-Fold Priced-Guarded Reflection vs. Naive ladder=1"
  python3 -I - << PY
out = "$OUT"
data = "$DATA"
def reorder(sexp_path, res_path, pfx):
    names = [ln.split()[1].lower() for ln in open(sexp_path) if ln.startswith("(:name ")]
    by_name = {ln.split()[0].lower(): ln for ln in open(res_path)}
    ordered = [by_name[n] for n in names if n in by_name]
    open(res_path, "w").writelines(ordered)
    open(pfx + ".even.txt", "w").writelines(ordered[0::2])
    open(pfx + ".odd.txt", "w").writelines(ordered[1::2])

reorder(f"{data}/listfn/lf250.sexp", f"{out}/lf250-struct.txt", f"{out}/lf250")
reorder(f"{data}/eclist/eclist.sexp", f"{out}/eclist-struct.txt", f"{out}/eclist")
reorder(f"{data}/sygus/sygus-strings.sexp", f"{out}/sygus-struct.txt", f"{out}/sygus")
reorder(f"{data}/1darc/1darc-900.sexp", f"{out}/1darc-detendo.txt", f"{out}/1darc-de")
PY

  python3 -I "$HERE/learn_guarded_lib.py" "$OUT/lf250-lib2-even.sexp" 8 "$OUT/lf250.even.txt"
  python3 -I "$HERE/learn_guarded_lib.py" "$OUT/lf250-lib2-odd.sexp" 8 "$OUT/lf250.odd.txt"
  python3 -I "$HERE/learn_guarded_lib.py" "$OUT/eclist-lib2-even.sexp" 8 "$OUT/eclist.even.txt"
  python3 -I "$HERE/learn_guarded_lib.py" "$OUT/eclist-lib2-odd.sexp" 8 "$OUT/eclist.odd.txt"
  python3 -I "$HERE/learn_guarded_lib.py" "$OUT/sygus-lib2-even.sexp" 8 "$OUT/sygus.even.txt"
  python3 -I "$HERE/learn_guarded_lib.py" "$OUT/sygus-lib2-odd.sexp" 8 "$OUT/sygus.odd.txt"
  python3 -I "$HERE/learn_guarded_lib.py" "$OUT/1darc-lib2-even.sexp" 8 "$OUT/1darc-de.even.txt"
  python3 -I "$HERE/learn_guarded_lib.py" "$OUT/1darc-lib2-odd.sexp" 8 "$OUT/1darc-de.odd.txt"

  sharded lf250-pguard-e 2 "$K1" tasks="$DATA/listfn/lf250.sexp" filter=even scope=none staged=1 det=1 endomap=1 guarded-lib="$OUT/lf250-lib2-odd.sexp" &
  pg1=$!
  sharded lf250-pguard-o 2 "$K1" tasks="$DATA/listfn/lf250.sexp" filter=odd scope=none staged=1 det=1 endomap=1 guarded-lib="$OUT/lf250-lib2-even.sexp" &
  pg2=$!
  sharded eclist-pguard-e 2 "$K1" tasks="$DATA/eclist/eclist.sexp" filter=even scope=none staged=1 det=1 endomap=1 guarded-lib="$OUT/eclist-lib2-odd.sexp" &
  pg3=$!
  sharded eclist-pguard-o 2 "$K1" tasks="$DATA/eclist/eclist.sexp" filter=odd scope=none staged=1 det=1 endomap=1 guarded-lib="$OUT/eclist-lib2-even.sexp" &
  pg4=$!
  sharded sygus-pguard-e 1 "$K1" tasks="$DATA/sygus/sygus-strings.sexp" filter=even scope=none budget=20000000 staged=1 det=1 endomap=1 guarded-lib="$OUT/sygus-lib2-odd.sexp" &
  pg5=$!
  sharded sygus-pguard-o 1 "$K1" tasks="$DATA/sygus/sygus-strings.sexp" filter=odd scope=none budget=20000000 staged=1 det=1 endomap=1 guarded-lib="$OUT/sygus-lib2-even.sexp" &
  pg6=$!
  sharded 1darc-pguard-e 6 "$K1" tasks="$DATA/1darc/1darc-900.sexp" filter=even scope=none budget=20000000 det=1 endomap=1 guarded-lib="$OUT/1darc-lib2-odd.sexp" &
  pg7=$!
  sharded 1darc-pguard-o 6 "$K1" tasks="$DATA/1darc/1darc-900.sexp" filter=odd scope=none budget=20000000 det=1 endomap=1 guarded-lib="$OUT/1darc-lib2-even.sexp" &
  pg8=$!
  sharded 1darc-ladder 2 "$K0" tasks="$DATA/1darc/1darc-900.sexp" limit=180 scope=none budget=20000000 ladder=1 &
  pg9=$!
  wait "$pg1" "$pg2" "$pg3" "$pg4" "$pg5" "$pg6" "$pg7" "$pg8" "$pg9"

  cat "$OUT/lf250-pguard-e.txt" "$OUT/lf250-pguard-o.txt" > "$OUT/lf250-pguarded.txt"
  cat "$OUT/eclist-pguard-e.txt" "$OUT/eclist-pguard-o.txt" > "$OUT/eclist-pguarded.txt"
  cat "$OUT/sygus-pguard-e.txt" "$OUT/sygus-pguard-o.txt" > "$OUT/sygus-pguarded.txt"
  cat "$OUT/1darc-pguard-e.txt" "$OUT/1darc-pguard-o.txt" > "$OUT/1darc-pguarded.txt"

  for lbl in lf250-pguarded eclist-pguarded sygus-pguarded 1darc-pguarded 1darc-ladder; do
    summarize "$lbl"
  done
fi

if [[ "$STAGE" == "all" || "$STAGE" == "omniglot" ]]; then
  echo ">>> Omniglot Rung 1: Unsupervised Background Learning -> Evaluation Compression & 1-Shot"
  make -C "$HERE" omniglot \
    OMNI_DIR="$DATA/omniglot" \
    BUILD_DIR="${OMNIGLOT_BUILD_DIR:-$WORK/omniglot-build}" \
    KERNEL_DIR="$K1" \
    OUT_REPORT="$OUT/omniglot-rung1.txt" \
    OUT_SAMPLES="$OUT/omniglot-samples.sexp" \
    OUT_VERIFY="$OUT/omniglot-v2-verify.txt"
fi
