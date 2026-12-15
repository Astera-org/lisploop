# Reproducing the reflective search experiments

Read the [report](../v2_reflective_search.md) and [decisions before measurement](protocol.md) together. Start in the repository root. The runs used SBCL 2.6.4.debian and Python 3.14.10 on Linux. The X5 bootstrap intervals also need NumPy. Commands below use Bash. Results contain costs, programs and digests. They omit the public example sets.

## Frozen trees

```bash
set -euo pipefail
R=$PWD
D=$R/docs/v2_reflective_search
W=$(mktemp -d)
make -C v2 x5-tasks
python3 -I v2/gates/make-x5-tasks.py "$W/replica-data" --independent-of v2/gates/results/tasks
python3 -I v2/gates/make-x5-tasks.py "$W/school-data" --count 384 \
  --independent-of v2/gates/results/tasks --curriculum "$W/replica-data"
python3 -I "$D/versions.py" restore x5 "$W/x5"
# For the other freezes, also build the remaining task files.
make -C v2 tasks public-tasks symmetry-tasks x7-tasks
for name in x7 contexts support axes typed; do
  python3 -I "$D/versions.py" restore "$name" "$W/$name"
done
```

The public gate downloads pinned data on first use. No public inputs are needed to build the isolated X5 tree. [The source archive](versions/sources.tar.xz) holds the exact Lisp and Python files by SHA-256, once per distinct body. `versions.py` uses the requested manifest to restore them in an empty directory and checks every byte, including the regenerated inputs. Local edits to the current solver cannot change the code that runs a previous experiment. The other freezes also include some legacy gate inputs. Their presence alone does not imply a search used them. For example, the X6 learner consumes the independent supply and never runs sufficiency selection.

Check the entire source index with `(cd "$D/versions" && sha256sum -c --quiet SHA256SUMS)`. The version-specific check is `python3 -I "$D/versions.py" check x5 "$W/x5"`. Neither command starts a learner. The reproduction steps require the data formats of this checkout. A changed task generator or a different baseline can make a data check fail.

The optional capacity studies and the three-pass curriculum use the extra input directories. Check the disjointness of the latter two datasets against the earlier exercises, including a swap of the input axes, with the following commands.

```bash
cd "$R"
python3 -I "$D/overlap.py" "$W/replica-data" --curriculum "$W/school-data" > "$W/overlap.txt"
cmp "$W/overlap.txt" "$D/results/x5/grade-overlap.txt"
```

## X5 runs

Use the restored X5 tree for the reported experiment. All four runs used the same parameters except for order and the position-pair switch. The commands below run one configuration at a time. The original four processes ran concurrently. To resume a training command, repeat it with `--resume`. Limits are cumulative. A checksum mismatch, changed settings or changed code must be investigated before resuming. Passing `--steps N` **instead** of a time limit reproduces the job boundary of a given snapshot without depending on the speed of the machine.

```bash
cd "$W/x5/v2"
for variant in b t; do
  flags=()
  if [[ $variant == t ]]; then flags+=(--transport); fi
  for seed in 1901 2919; do
    r="gates/results/$variant$seed"
    python3 -I gates/x5.py --out "$r" --seed "$seed" --seconds 36000 "${flags[@]}"
    for h in h01 h10; do
      python3 -I gates/x5-score.py "$r" --checkpoint "$h" --jobs 5
    done
    for h in h0{2..9}; do
      python3 -I gates/x5-score.py "$r" --checkpoint "$h" --arms full --skip-ablations
    done
    for h in h0{2..9}; do
      python3 -I gates/x5-score.py "$r" --checkpoint "$h" --jobs 3 --out "$W/extra-$variant$seed/$h" \
        --arms library no-policy no-guards no-words no-theory --skip-ablations
    done
    python3 -I "$D/x5-reports.py" "$r" "$W/tables-$variant$seed" --kernel .
    python3 -I "$D/guidance.py" "$r" "$W/extra-$variant$seed" "$W/growth-$variant$seed" --kernel . --hours 10
  done
done
```

`x5.py` hashes the training code, SBCL version and three data files. The scorer checks those hashes and the committed journal prefix, then records its own file and data digests in `score.json`. Each completed arm has checksums of the measurements and programs. For an interrupted score, repeat that same scoring command with `--resume`. Missing arms are recomputed. Changed result bytes in a completed arm are rejected.

### Rebuild the tables from the original runs

For the exact checkpoints use a fresh restore of `x5` **without rerunning the training loop above**. A wall clock run cannot pick out exactly the same last jobs. Keep the supplied recovery files next to the main archives. The two `tar` commands in the loop extract each complete journal, ten snapshots, the scored programs, receipts and decisions, plus the intermediate guidance arms. Only the raw measurement files are extracted. The Python checks recompute all the tables and check the run and score fingerprints. The final two sensitivity checks also require the X4 recipe data and `replica-data` generated at the start of this guide.

```bash
cd "$W/x5/v2"
X=$PWD/gates/results
P=$D/results/x5
runs=(b1901 b2919 t1901 t2919)
export OPENBLAS_NUM_THREADS=1
for key in "${runs[@]}"; do
  mkdir "$X/$key" "$W/extra-$key"
  tar -xf "$P/$key.tar.xz" -C "$X/$key"
  tar -xf "$P/$key-guidance.tar.xz" -C "$W/extra-$key"
  python3 -I "$D/x5-reports.py" "$X/$key" "$W/tables-$key" --kernel .
  python3 -I "$D/guidance.py" "$X/$key" "$W/extra-$key" "$W/growth-$key" --kernel . --hours 10
  diff -r "$P/$key" "$W/tables-$key"
  diff -r "$P/$key-guidance" "$W/growth-$key"
done
python3 -I "$D/returns.py" . "$W/returns" "${runs[@]}" --last 10 --contrasts b/t
python3 -I "$D/return-slices.py" "$W/returns"
diff -r "$P/returns" "$W/returns"
for h in 1 10; do
  printf -v hour "h%02d" "$h"
  python3 -I "$D/overlap.py" "$W/replica-data" "$X"/{b1901,b2919,t1901,t2919}/score/"$hour" |
    cmp - "$P/overlap-h$h.txt"
done
echo "Verified primary scores and returns."
```

The same extracted checkpoint directories serve as inputs to all subsequent experiments on those histories. The interval estimates use the resampling code in the pinned kernel. In particular the unit of resampling is a recipe, pairing its two input distributions. Counting both input distributions as two independent recipes overstates the amount of evidence.

### Shorter controls

```bash
cd "$W/x5/v2"
python3 -I "$D/test_restart.py" "$W/restart" --tree "$W/x5"
for mode in full witness; do
  sbcl --dynamic-space-size 12000 --script "$D/validation.lisp" "$mode" 800 4195 180000 > "$W/$mode.sexp"
done
cmp "$W/full.sexp" "$W/witness.sexp"
for mode in sweep restart; do
  sbcl --dynamic-space-size 12000 --script "$D/campaign.lisp" "$mode" > "$W/campaign-$mode.sexp"
done
for mode in off order degree both; do
  sbcl --dynamic-space-size 10000 --script "$D/relations.lisp" "$mode" 5000000 > "$W/relations-$mode.sexp"
done
```

These commands check interruption, dominance pruning, ablation order and the two separate relational proposals. They score on training or calibration samples. The paired validation output omits effort fluctuations and should be byte-identical. The campaigns follow different deletion orders and need not end at the same local optimum.


## X7 and the context experiments

```bash
cd "$W/x7/v2"
sbcl --dynamic-space-size 6000 --script gates/x7.lisp jobs=12 keep arms=cold-p1,cold-p4,placebo,memo,replay,replay+memo,op-order,name-price,route-policy,counts-all,struct-noreplay,full-noguard,full,full+wake,unrestricted,wake
python3 -I "$D/x7-results.py" gates/results/x7-work-* --out "$W/x7-tables"
python3 -I "$D/support.py" "$W/collision" --kernel "$W/support/v2" --jobs 12
python3 -I "$D/support.py" "$W/likelihood" --kernel "$W/axes/v2" --jobs 14 --predictive
python3 -I "$D/context.py" "$W/calibration" --kernel "$W/contexts/v2" --jobs 16
python3 -I "$D/typed.py" "$W/typed.txt" --kernel "$W/typed/v2"
python3 -I "$D/versions.py" restore lc1 "$W/lc1"
cd "$W/lc1/v2"
sbcl --dynamic-space-size 6000 --script gates/x7.lisp jobs=10 keep arms=cold-p4,memo,replay,replay+memo,full,full+context
python3 -I "$D/x7-results.py" gates/results/x7-work-* --out "$W/context-tables"
python3 -I "$D/support.py" "$W/language" --kernel "$W/support/v2" --jobs 10 --contrastive
python3 -I "$D/support.py" "$D/results/support/language.tsv.xz" --pooled | cmp - "$D/results/support/pooled.txt"
```

The X7 command keeps per-task forms in a fresh work directory. An exit status of 2 on an incomplete list of controls is intentional. A subset run cannot certify the whole gate. The ordered-language comparison uses `admit` for the selected chain and `proposed` for the unordered control. For the likelihood rows, `admit` is the primary one-average-task prior, `proposed` is the single-cell sensitivity control. For calibrated rows, `admit` is the decision after filtering by the inner validation fold and `proposed` is the unfiltered decision. For each task both possible actions have the same available budget after the screen. Only the reporting program sees the test results. The typed stress script checks execution contracts. It gives no out-of-sample credit for fitting examples.


## Coordinate experiment and oracle intervention

Set `ARC_TRAINING` to the local ARC-AGI-1 public training folder. The hashes in each manifest identify the inputs. The other generator needs no outside data.

```bash
cd "$W/axes/v2"
for arm in cold product prefix pullback; do
  python3 -I gates/arc1.py --source "$ARC_TRAINING" --out "$W/develop-$arm" --arm "$arm" --jobs 4
  for mode in none single sequential counterexample; do
    args=()
    if [[ $mode != none ]]; then args+=("$mode"); fi
    sbcl --dynamic-space-size 8000 --script "$D/coordinate-transfer.lisp" "$arm" "${args[@]}" > "$W/$mode-$arm.txt"
  done
done
python3 -I "$D/coordinates.py" "$W"/develop-{cold,product,prefix,pullback}
for mode in none single sequential counterexample; do
  python3 -I "$D/coordinates.py" "$W/$mode"-{cold,product,prefix,pullback}.txt
done
```

`none` runs with the normal search cap and no oracle. The other three controls pay for verification and finite oracle queries from the same cap. Compare like modes when attributing savings to the representation.


## Depth two and the price of a question

From the repository root, `make -C v2 x6` runs the literal gate. `make -C v2 x6-transfer X6_EXTRA="--three --controls" JOBS=8` runs the three-function experiment from scratch, including acquisition, supervised selection and 64 matched controls. The ordinary two-function experiment takes `--placements` or `--controls`. Each invocation writes to a fresh directory. For a quick check of all paired comparisons including archived prices and programs, use the shell variables from the start of this guide.

```bash
cd "$D"
python3 -I depth.py results "$W/depth-tables" > "$W/depth-report.txt"
for file in pairs.tsv draws.tsv; do
  cmp "$W/depth-tables/$file" "results/depth/$file"
done
cmp "$W/depth-report.txt" results/depth/report.txt
python3 -I ambiguity.py results > "$W/ambiguity.tsv"
cmp "$W/ambiguity.tsv" results/ambiguity/summary.tsv
python3 -I questions.py "$W/questions.tsv" --report results/questions/decisions.tar.xz
cmp "$W/questions.tsv" results/questions/summary.tsv
```

To reproduce the original runs in their own trees, restore the following versions. Use the independent data instructions below to create `$W/school-data` for the additional ground check. The X6 runner itself never reads the X5 task files. Use a free output folder for each command. Each decisions archive omits the large generated inputs, retaining the recipes, input digests, accepted dictionary, programs, scores and logs.

```bash
cd "$D"
for k in depth choice functional triple ambiguity; do
  python3 -I versions.py restore "$k" "$W/$k"
done
for k in depth choice functional triple; do
  flags=()
  if [[ "$k" == choice ]]; then flags+=(--controls); fi
  if [[ "$k" == functional ]]; then flags+=(--placements); fi
  if [[ "$k" == triple ]]; then flags+=(--three --controls); fi
  python3 -I "$W/$k/v2/gates/x6-transfer.py" "$W/$k/run" --jobs 8 "${flags[@]}"
  (cd "$W/$k/run" && sha256sum -c SHA256SUMS)
  python3 -I reference.py "$W/$k/run/inputs" --kernel "$W/$k/v2"
done
python3 -I questions.py "$W/queries" --kernel "$W/ambiguity/v2" --jobs 6 --pack "$W/questions.tar.xz"
python3 -I questions.py "$W/queried.tsv" --report "$W/questions.tar.xz"
cmp "$W/queried.tsv" results/questions/summary.tsv
for seed in {7001..7016}; do
  python3 -I reference.py "$W/queries/$seed" --recipes "$W/queries/recipes.json" --kernel "$W/ambiguity/v2"
done
```

The question experiment reads the five selected names from the archived `triple` submission. Its separate chooser, labeler, revision and scorer processes receive different inputs. For every trial, `initial.sexp` is the original fit and decision cost. `requests.sexp` contains the signature, remaining allowance and inputs. `labels.sexp` holds the responses. `submitted.sexp` precedes all test scoring. A full independent rerun matched all sixteen directories byte for byte. The [primitive evaluator checks](results/questions/reference.txt) cover the full generated corpus.

```bash
cd "$W/ambiguity/v2"
for pair in "functional basisshort" "triple basisshort" "triple vetted"; do
  read -r k a <<< "$pair"
  given="$W/$k/run/inputs/train.sexp"
  dir="$W/$k/run/$a"
  report="$W/$k-$a.tsv"
  sbcl --dynamic-space-size 7000 --script "$D/function-ambiguity.lisp" "$given" "$dir/" > "$report"
  sbcl --dynamic-space-size 7000 --script "$D/check-ambiguity.lisp" "$report" "$given" "$dir/entries.sexp"
  xz -dc "$D/results/ambiguity/$k-$a.tsv.xz" | cmp - "$report"
done
python3 -I "$D/versions.py" restore gradedAmb "$W/gradedAmb" --replica "$W/school-data"
for pair in "ambiguity 4195" "gradedAmb 1877"; do
  read -r tree seed <<< "$pair"
  cd "$W/$tree/v2"
  for mode in off both; do
    report="$W/$seed-$mode.tsv"
    sbcl --dynamic-space-size 7000 --script "$D/ground-ambiguity.lisp" "$seed" "$mode" > "$report"
    sbcl --dynamic-space-size 7000 --script "$D/check-ambiguity.lisp" "$report" "$seed" "$mode"
    xz -dc "$D/results/ambiguity/$seed-$mode.tsv.xz" | cmp - "$report"
  done
done
```

## Additional frozen versions

For individual reruns, choose the names in `versions/`. The loop below skips the recurring-pair and inference experiments. They require the data generated for their matched curricula. The special data directories supply X5 inputs only. Use the same absolute `D` and `W` established above, including if you skip sections of the guide. Restore each destination **once**. Skip a later `restore` command for a name already restored by the loop, or use `check` there. Each tree needs a fresh directory.

```bash
cd "$R"
for snap in "$D"/versions/*; do
  name=$(basename "$snap")
  if [[ -d "$W/$name" ]]; then
    python3 -I "$D/versions.py" check "$name" "$W/$name"
    continue
  fi
  extra=()
  case "$name" in
    cycle-*|follow-*|inference-*|shared-*|stageAccess) continue ;;
    graded*) extra+=(--replica "$W/school-data") ;;
    replica*) extra+=(--replica "$W/replica-data") ;;
  esac
  python3 -I "$D/versions.py" restore "$name" "$W/$name" "${extra[@]}"
done
```

### Conditional charts, refutations and learning

The early `separators.csv` was a development log before the distinct-source support charge. No freeze exists at that exact point. The X5 and X7 freezes agreed on a repeat differing only in dependency and total charges on 24 rows. The report uses `late-separators.csv`.

```bash
cd "$W/x5"
sbcl --script "$D/separators.lisp" | cmp - "$D/results/x5-separators.csv"
cd "$W/tree15"
sbcl --script "$D/separators.lisp" | cmp - "$D/results/late-separators.csv"
python3 -I "$D/summarize.py" "$D/results/late-separators.csv"
cd "$W/tree4/v2"
sbcl --script "$D/tree-cuts.lisp" > "$W/columns.tsv"
xz -dc "$D/results/trees/tree-cuts.tsv.xz" | cmp - "$W/columns.tsv"
python3 -I "$D/tree-rank.py" "$W/columns.tsv" | cmp - "$D/results/trees/rank.tsv"

cd "$R"
for run in 'original trees tree9' 'marks marks tree12' 'transfer transfer tree13' 'pricing pricing tree15'; do
  read -r series record last <<< "$run"
  python3 -I "$D/trees.py" "$D/results/$record" --series "$series" --tables-only --replay "$W/$last"
  python3 -I "$D/trees.py" "$W/redone/$record" --series "$series" --work "$W" --jobs 6 --compare "$D/results/$record"
done
```

The first invocation rebuilds the summary tables and judges the frozen terms with the VM. The second repeats all the searches. Omitting `--replay` when verifying tables avoids the VM dependency. CPU readings vary. The original stages did not all measure every field, so the comparison uses the fields present in the archived records.

```bash
for stage in 'tree13 collateral' 'tree15 repriced'; do
  read -r kernel record <<< "$stage"
  more=()
  if [[ $record == repriced ]]; then more+=(--trace-prior "$D/results/collateral"); fi
  python3 -I "$D/tree-cost.py" "$D/results/$record" --tables-only --trace "$W/$kernel" "${more[@]}"
  python3 -I "$D/tree-cost-run.py" "$W/$kernel" "$W/gates-$record" --parallel 3 --jobs 2
  python3 -I "$D/tree-cost.py" "$W/redone/$record" --pack "$W/gates-$record" --trace "$W/$kernel" \
    --compare "$D/results/$record" "${more[@]}"
done
for sample in 'tree13 lf250 c224' 'tree14 lf250 c224' 'tree14 eclist ec044' 'tree15 eclist ec044'; do
  read -r kernel suite task <<< "$sample"
  cd "$W/$kernel/v2"
  CHART_TRACE=1 CHART_STEPS=nested sbcl --script "$D/tree-trace.lisp" "$suite" "$task" \
    > "$W/steps.txt" 2> "$W/problems.txt"
  for what in steps problems; do
    xz -dc "$D/results/repriced/$kernel-$task-$what.txt.xz" | cmp - "$W/$what.txt"
  done
done
cd "$R/v2"
for job in tests/run.lisp gates/x6.lisp 'gates/x3.lisp quick' gates/x9.lisp; do
  sbcl --dynamic-space-size 10000 --script "$D/nested-default.lisp" $job
done
```

The final commands exercise the current tests at a changed global default. The four saved `nested-*.log.xz` in `results/repriced` record the tests present when that choice was assessed. The `checkout` and `exchange` experiments below cover the additional effect of changing the learning process itself.

### Learning and using a library

The numbered versions in [rerun.py](rerun.py) are significant. For example the grouped control, split prices and final placement use different copies of the planner. The verification commands below read the supplied compressed records. They run the validators with normal Python assertions enabled and compare regenerated reports byte for byte. None of the `--tables-only` commands writes to the archive.

```bash
cd "$D"
studies=(nomination repair partition stress forest composition cross tables
         order reuse unresolved fresh slack groups allocation rivals slices split
         horizon retrieve tariff retain capacity served checkout exchange conflicts
         rescue quantum opening conditional confirmation switch veto veto-wide)
python3 -I rerun.py results "${studies[@]}" --tables-only
for app in credit receipt panels; do
  python3 -I "$app.py" "results/$app" --tables-only
done
python3 -I receipt-check.py results/receipt --tables-only
```

To repeat the actual search, restore the listed trees, `$W/school-data` and the four `h01.sexp` checkpoints from the primary run in `$W/x5/v2/gates/results/{b1901,b2919,t1901,t2919}`. A time-limited rerun on a faster or slower machine can have a different grammar by the first hour. Use the archived states for exact comparisons. All studies can share the same empty output directory, in this order. Allow a large memory margin per concurrent SBCL process and do not run two drivers writing the same paths. These are substantial workloads. Start with a single named study to inspect individual programs. A study can require predecessor measurements.

```bash
cd "$D"
A="$W/measurements"
mkdir "$A"
python3 -I rerun.py "$A" --work "$W" --jobs 4 nomination repair partition stress forest composition cross \
  tables order reuse unresolved fresh slack groups allocation rivals slices split horizon retrieve tariff retain \
  capacity served checkout exchange
python3 -I credit.py "$A/credit" --work "$W" --prior "$A/served" --jobs 4
python3 -I receipt.py "$A/receipt" --work "$W" --prior "$A/credit" --jobs 4
python3 -I receipt-check.py "$A/receipt" --source "$A/receipt" --tree "$W/served"
python3 -I panels.py "$A/panels" --work "$W" --prior "$A" --jobs 4
python3 -I rerun.py "$A" --work "$W" --jobs 4 conflicts quantum rescue opening conditional confirmation switch veto veto-wide veto-more
python3 -I test_restart.py "$W/test-confirm" --tree "$W/confirm" --packed --split --admission witness-first \
  --acquisition roots --confirm-model
```

The `slices` study uses the archived prior dictionaries as its starting points. Each enlarged-panel study checks the active dictionary against the primitive schedule and checks every omission against the complete model. `conflicts.py` and `quantum.py` replay diagnostics on the validation problems. `rescue.py` and `opening.py` check the calls and omissions used to propose a new opening group. `conditional.py` reconstructs the choice on each context, compares the unguarded control with its predecessor and verifies the final panel. `confirmation.py` checks both price ranges including skipped trials. Fees reported for multiple placements include the cost of each live alternative actually tried. Additional independent checks are separate. A fresh run can vary in CPU time or wall time even where programs and charges agree.

The `switch` study uses `confirm` and `gradedconfirm` with the same controls in `panels.lisp`. A preliminary price comparison against the earlier `served` release differed on four primitive costs in the school data. Both columns were run again with the same version. The `switch-control.py` table permutes choices after pricing all alternatives independently. Per-arm work is the cost of the selected alternative, including a shared decision allowance of one unit per row, 30 to read the profile, 16 for a Boolean formula or lookup, plus measured label work. The `veto` studies use `filters` and `gradedfilters`, where optional `:primitive-words` limits which expressions can form the words. The first two compare against the ordinary admissions under `switch`. The additional four orders in `veto-more` include their own controls.

### Longer restart checks

Use a fresh output directory for each command. This tests every job and state transition through 1,536 steps, including a break after 887. The score check uses twelve validation tasks. It does not evaluate the reserved stream.

```sh
for arm in c p q
do
  python3 -I long-restart.py "$W/confirm" "$W/long-$arm" "$arm" | cmp - "$A/confirmation/long-$arm.txt"
done
```


### Three-pass curriculum

Use `graded` and `gradedPolicy` with the generated `school-data`. The first command group repeats the measurements on the saved runs. It checks training identities and prefixes, evaluates both control comparisons and regenerates the acquisition tables. The report says `missed` for each of the four orders.

```bash
cd "$R"
E="$W/verify-school"
mkdir -p "$E"
for run in b1877 b6217 j1877 j6217; do
  mkdir "$E/$run"
  tar -xf "$D/results/graded/$run.tar.xz" -C "$E/$run"
  python3 -I "$D/curriculum.py" report "$E/$run" --kernel "$W/graded/v2"
  diff -qr "$D/results/graded/$run" "$E/$run/report"
done
python3 -I "$D/acquisition.py" "$D/results/acquisition" "$E/acquisition" --kernel "$W/gradedPolicy/v2"
for file in "$E"/acquisition/*.tsv; do cmp "$file" "$D/results/acquisition/${file##*/}"; done
```

For fresh trajectories use the following. Only the first four runs have third-pass scores. The later six runs compare acquisition, with the standard arm checked against the first two joint schedules. Elapsed times and memory will differ.

```bash
cd "$W/graded/v2"
for seed in 1877 6217; do
  for tag in b j; do
    opts=()
    if [[ $tag == j ]]; then opts+=(--packed --joint); fi
    run="gates/results/$tag$seed"
    python3 -I gates/x5.py --out "$run" --seed "$seed" --staged "${opts[@]}"
    for stage in pass1 state report; do
      python3 -I "$D/curriculum.py" "$stage" "$run" --kernel . --jobs 4
    done
  done
done

cd "$W/gradedPolicy/v2"
for seed in 1877 6217; do
  for pair in j:standard r:roots a:adaptive; do
    python3 -I gates/x5.py --out "gates/results/${pair%:*}$seed" --seed "$seed" \
      --staged --packed --joint --acquisition "${pair#*:}"
  done
done
python3 -I "$D/acquisition.py" gates/results "$W/acquisition-new" --kernel .
```

### The independent comparison

`preReplica` and `replica` have the same executable files. To repeat the full-size restart comparisons on the former tree, use the preceding `long-restart.py` commands with `preReplica` in place of `confirm`. Compare the journal digest, cell counts and diagnostic digest between versions. The manifest and the training identity in the state include the changed source hashes. For the new data restore with `--replica`. The twelve learners ran concurrently, with scoring in separate processes after each release. The commands show a serial replay. One training process failed and was resumed as described below. Use `--steps N` in place of `--train` for a fixed job count. Scores at a machine-dependent hour can change even with identical decisions up to that step.

```bash
cd "$R"
python3 -I "$D/versions.py" restore preReplica "$W/preReplica"
python3 -I "$D/versions.py" restore replica "$W/replica" --replica "$W/replica-data"
cd "$W/replica/v2"
runs=()
for variant in b c s p t q; do
  for seed in 4057 5581; do
    k=$variant$seed
    runs+=("$k")
    python3 -I "$D/replica.py" "$variant" "$seed" --train
    for h in {1..10}; do
      python3 -I "$D/replica.py" "$variant" "$seed" --hour "$h"
    done
    r=gates/results/$k
    python3 -I "$D/x5-reports.py" "$r" "$W/tables-$k" --kernel .
    python3 -I "$D/guidance.py" "$r" "$r/guidance" "$W/growth-$k" --kernel .
  done
done
python3 -I "$D/returns.py" . "$W/returns-replica" "${runs[@]}" --contrasts b/p c/p s/p p/t t/q \
  --evidence "$D/results/replica"
python3 -I "$D/return-slices.py" "$W/returns-replica"
cd gates/results
python3 -I "$D/campaigns.py" "${runs[@]}" > "$W/campaigns-replica.tsv"
python3 -I "$D/opportunity.py" "$W/replica" "$W/recipes-replica" "${runs[@]}"
```

For the first experiment, use the original four runs and give `returns.py` the contrast `b/t`. Keep the interruption evidence in `results/x5`. The two other scripts work the same way. `campaigns.py` reads complete campaigns in the committed journal, reevaluates the verdict from both sets of 64 prices for each comparison and reconstructs the active memberships. A final incomplete campaign has already been charged in total expenditure. It has no final admission decision. `opportunity.py` obtains the actual panel through `module-panel.lisp` and reads the generator index strictly outside the learner. It uses the first attempt on a target to distinguish an opportunity on a new question from another attempt on an old one.


### Verifying the independent results without ten hours of training

Start from a **fresh** restored `replica`. Unpack the original files in place of the `replica.py` invocations above, in the inner loop just after setting `k`. Leave all the analysis commands in place. Use new table directories. The guidance archives supply the five additional scorings for the intermediate eight hours. They share the main checkpoint, job table and evaluation input.

```bash
r=gates/results/$k
mkdir -p "$r/guidance"
tar -xJf "$D/results/replica/$k.tar.xz" -C "$r"
tar -xJf "$D/results/replica/$k-guidance.tar.xz" -C "$r/guidance"
```

The saved interruption is specific to this run. For an uninterrupted fresh run, use an empty directory as `--evidence`. The archived `t4057` was restarted by repeating its training command with `--resume --heap 36000`. The manifest excludes the heap size. Preserve the current journal, state, log and process receipt **before** restarting if investigating a new failure. A clean job boundary in another process may never reproduce that failure.

Run the following in the restored `replica/v2` with the **archived** learner to verify the interruption and both comparisons of memory usage. The recovery file includes the original checkpoint and the failure diagnostic. The pressure report checks every deterministic event field in each saved replay against the resumed journal.

```bash
P="$D/results/replica"
python3 -I "$D/recovery.py" "$P/t4057-recovery.tar.xz" gates/results/t4057
mkdir "$W/saved-pressure"
cp -R "$P/pressure/." "$W/saved-pressure/"
python3 -I "$D/pressure-report.py" gates/results/t4057 "$W/saved-pressure"
cmp "$W/saved-pressure/pressure.tsv" "$P/pressure/pressure.tsv"
```

To measure again, still from that tree, use the same archived inputs. The drivers create independent continuations, without changing the archive. The standard learner writes periodic checkpoints. Both offline experiments omit that I/O and take one sample per completed job with step, dynamic bytes before and after optional compaction, allocation, trigger and microseconds of CPU.

```bash
for n in 12000 36000; do
  python3 -I "$D/pressure.py" "$PWD" "$W/press$n" --heap "$n"
done
python3 -I "$D/pressure.py" "$PWD" "$W/press12000h6" --boundary h06
for mode in original collect; do
  python3 -I "$D/pressure.py" "$PWD" "$W/press$mode" --boundary h06 --replay "$mode"
done
python3 -I "$D/pressure-report.py" gates/results/t4057 "$W/pressure" --prefix "$W/press"
```

### Recurring pairs

The matched worlds share all evaluation inputs and the first-pass curriculum. The comparison uses two separate files for each pass and scores every final name omission. `recurrence.py` verifies an operation histogram for each matched training pair, byte equality for the shared inputs, nondegenerate construction, and the original fingerprint exclusions. The four frozen sources use the corresponding generated task files. The extra probe is strictly offline.

```bash
cd "$R"
python3 -I "$D/recurrence.py" v2/gates/results/tasks "$W/replica-data" "$W/school-data" "$W/contexts-data"
python3 -I "$D/bare-pairs.py" "$W/contexts-data" "$W/pair-probes.sexp"
mkdir "$W/check-pairs"
for side in directA directB indirectA indirectB; do
  cd "$R"
  python3 -I "$D/versions.py" restore "cycle-$side" "$W/cycle-$side" --replica "$W/contexts-data/$side"
  cd "$W/cycle-$side/v2"
  for seed in 2633 4567; do
    r="gates/results/cycle$seed"
    python3 -I gates/x5.py --out "$r" --seed "$seed" --staged --packed --split \
      --admission witness-first --acquisition roots
    python3 -I gates/x5-score.py "$r" --checkpoint pass1 --arms cold library full --skip-ablations --jobs 1
    python3 -I gates/x5-score.py "$r" --checkpoint state --arms library full --jobs 1
    for phase in pass1 state; do
      sbcl --script "$D/bare-pairs.lisp" "$r/$phase.sexp" "$W/pair-probes.sexp" \
        > "$W/check-pairs/$side-$seed-$phase.tsv"
    done
  done
done
cd "$R"
python3 -I "$D/recurrence-report.py" "$W/cycle" "$W/check-pairs" "$W/recurrence"
```

The `exposure.tsv` table uses `other-own` for the comparison between two actual runs on each task. `first-own` uses the common pass-one outcomes as the control. A row for a family of tasks with the same pair includes both input distributions. `pairs.tsv` distinguishes entire named functions, matches to parts, and contexts where one shared input expression is replaced. The probe neither adds a definition nor changes the budget. `omissions.tsv` records callers removed alongside the target.


#### Did a new pair pay for its name?

For a shorter verification from packaged runs, use the generated contexts above. The following extracts each archive to a fresh tree, checks the task and code digests, checks every saved score, redoes the offline probes and compares the derived tables with the report. Omit `--repeat` to reuse the packaged probes. The default set includes the two cut studies. To check only the original runs, add `--tags cycle`.

```bash
cd "$R"
python3 -I "$D/cycle-check.py" "$W/restored" "$W/contexts-data" --repeat "$W/pair-probes.sexp"
python3 -I "$D/restrict.py" "$W/restored/cycle/cycle" "$W/restricted" --run --jobs 2 > "$W/groups.tsv"
cmp "$W/groups.tsv" "$D/results/recurrence/restrict/summary.tsv"
python3 -I "$D/interaction.py" "$W/restored/cycle/cycle-directA/v2" "$W/restricted" > "$W/interaction.tsv"
cmp "$W/interaction.tsv" "$D/results/recurrence/interaction.tsv"
```

The grouped ablations use fresh, non-resumable scoring inputs with new identities. The learner and original checkpoints never see an intervention or probe label. The single-removal check matches all deterministic fields of the archived individual control, including programs. The remaining commands repeat the follow-up on naming subexpressions from scratch. The `cycle-check.py` replay above already runs `cut-counts.lisp` for the original runs.

```bash
for tag in bitcut sitecut; do
  mkdir "$W/$tag-probes"
  for side in directA directB indirectA indirectB; do
    cd "$R"
    python3 -I "$D/versions.py" restore "cycle-$side-$tag" "$W/$tag-$side" --replica "$W/contexts-data/$side"
    cd "$W/$tag-$side/v2"
    for seed in 2633 4567; do
      r="gates/results/$tag$seed"
      python3 -I gates/x5.py --out "$r" --seed "$seed" --staged --packed --split \
        --admission witness-first --acquisition roots
      python3 -I gates/x5-score.py "$r" --checkpoint pass1 --arms cold library full --skip-ablations --jobs 1
      python3 -I gates/x5-score.py "$r" --checkpoint state --arms library full --jobs 1
      for phase in pass1 state; do
        sbcl --script "$D/bare-pairs.lisp" "$r/$phase.sexp" "$W/pair-probes.sexp" \
          > "$W/$tag-probes/$side-$seed-$phase.tsv"
      done
    done
  done
  python3 -I "$D/recurrence-report.py" "$W/$tag" "$W/$tag-probes" "$W/$tag-report" --tag "$tag"
done
```

### Store operations

For the measured X8 run, start in `$W/preReplica/v2` and run `sbcl --noinform --dynamic-space-size 6000 --script gates/x8.lisp`. The current convenience target is `make -C v2 x8` from the repository root. Compare the search outputs, trials, codes, costs, outside-domain behavior and checks with [the measured log](results/x8.txt). Timing varies.


For the aligned-input intervention, use the `domain1` revision and run both controls before summarizing them.

```bash
cd "$R"
python3 -I "$D/versions.py" restore domain1 "$W/domain1"
cd "$W/domain1/v2"
for mode in control aligned; do
  sbcl --noinform --dynamic-space-size 6000 --script gates/x8.lisp "$mode" > "$W/x8-$mode.txt"
done
python3 -I "$D/x8-review.py" "$W/x8-control.txt" "$W/x8-aligned.txt" > "$W/x8-review.tsv"
cmp "$W/x8-review.tsv" "$D/results/x8-review.tsv"
```

## Additional position and value experiments

The position comparison above uses `axes`. Subsequent studies add an integer expression over one or two readings. Keep the full allowance at 20M on the ARC-AGI-1 training tasks. Each ARC directory includes a manifest of input and source hashes, all printed programs, outcomes and a digest of the table. Compare digests within a run. To compare across runs use `arc-evidence.py`, which checks the fingerprints, task sets, cost bounds, outcomes and programs. Timing and allocation fields can differ.

### Reproduction without an ARC installation

These transfers use the generators in this directory. The [replay driver](transfer-replay.py) can list the exact revisions and commands, restore them into the specified working directory and compare each generated task result to the archive. It ignores CPU and compares every other field present. The earliest six runs have no columns for oracle and round counts. Comparisons with a `.log.xz` file also require the blind review traces to match byte for byte.

```bash
cd "$R"
python3 -I "$D/transfer-replay.py" "$W" --list
# Short example
python3 -I "$D/transfer-replay.py" "$W" --match '^pricedreview-rect5-val-blind$'
# All 102 runs
python3 -I "$D/transfer-replay.py" "$W" --jobs 2
cd "$D/results/value"
python3 -I "$D/review.py" . | cmp - review.tsv
python3 -I "$D/schedules.py" . | cmp - schedules.tsv
python3 -I "$D/value-transfer.py" $(awk -F '\t' '$2=="all"{print $1 ".txt"}' transfer.tsv) | cmp - transfer.tsv
python3 -I "$D/batch.py" multi | cmp - batch.tsv
python3 -I "$D/batch.py" review-multi | cmp - review-batch.tsv
```

`pos1` compares the older and earlier scheduled value search against pure reindexing. `preserve` uses uniqueness, preservation of the normalized histogram or both. `product` supplies a positive rectangle declaration, with lower limits at the observed minimum and at one. `plainreview` and `pricedreview` separate prefiltering and caching from the domain changes. `legal` distinguishes requiring the chosen term to be total on the sample from additionally discounting a rival's fault. The `blind` rows have no external oracle. For `batch`, verification, refinement, the consumed positions and every extra oracle query enter the same 2M budget. `-8-` indicates an increased 8M budget for the value tasks. Every transfer also has an independent bill for the checks.

For the catalog and stream batch comparisons, `factor9` is the baseline and `review1` repeats the comparison using the revised review, outside the value-specific experiment. Use existing restored versions from the previous command or restore the missing ones first.

```bash
for v in factor9 review1; do
  if [[ ! -d "$W/$v" ]]; then python3 -I "$D/versions.py" restore "$v" "$W/$v"; fi
  cd "$W/$v/v2"
  prefix="$W/$v-multi"
  for mode in counterexample batch; do
    for panel in catalog stream; do
      for n in 3 5 10; do
        sbcl --dynamic-space-size 7000 --script gates/cegis.lisp "$mode" 5000000 "$n" "$panel" \
          > "$prefix-$panel-$n-$mode.sexp"
      done
    done
    for arm in cold pullback; do
      sbcl --dynamic-space-size 7000 --script "$D/coordinate-transfer.lisp" "$arm" "$mode" \
        > "$prefix-axis-$arm-$mode.txt"
    done
  done
  python3 -I "$D/batch.py" "$prefix" > "$prefix.tsv"
done
cmp "$W/factor9-multi.tsv" "$D/results/value/batch.tsv"
cmp "$W/review1-multi.tsv" "$D/results/value/review-batch.tsv"
```

### From the positional dependency to an ARC attempt

Set `ARC_TRAINING` as above. The first command for `value-support.py` is a diagnostic on the demonstrations using `confirm`. It reports which dependency tests a retained pair of positions can settle without constructing a quotient.

```bash
cd "$R"
if [[ ! -d "$W/confirm" ]]; then python3 -I "$D/versions.py" restore confirm "$W/confirm"; fi
python3 -I "$D/value-support.py" "$W/value-support" --tree "$W/confirm" --source "$ARC_TRAINING" \
  > "$W/dependency.tsv"
cmp "$W/dependency.tsv" "$D/results/value/summary.tsv"
cd "$D/results"
python3 -I "$D/value-support.py" value | cmp - value/summary.tsv
for table in arc shape-arc; do
  args=()
  while read -r version arm; do
    if [[ $version == axes ]]; then
      args+=("axes=axes/develop-$arm")
    else
      args+=("$version=value/$version-$arm-develop")
    fi
  done < <(tail -n +2 "value/$table.tsv" | cut -f1,2)
  python3 -I "$D/arc-evidence.py" "${args[@]}" | cmp - "value/$table.tsv"
done
for entry in value/*-develop; do
  tag=${entry#value/}
  version=${tag%%-*}
  arm=${tag#*-}
  arm=${arm%-develop}
  if [[ ! -d "$W/$version" ]]; then python3 -I "$D/versions.py" restore "$version" "$W/$version"; fi
  (cd "$W/$version/v2" && python3 -I gates/arc1.py --source "$ARC_TRAINING" --arm "$arm" \
    --split develop --limit 200 --budget 20000000 --out "$W/$tag" --jobs 2)
done
```


### Transferring transitions and typed definitions

Use `$W/school-data` from the first section. Extract the two `h01.sexp` files from the primary b1901 and b2919 runs to the restored `$W/x5/v2/gates/results/<run>/` directories, or use the files already there. The archive-specific choices have to agree with the tables for exact comparison. All four drivers accept their archived folder as the first argument and can recompute the summary without running SBCL when `--work` is omitted.

```bash
cd "$R"
for version in transition1 uniform1; do
  python3 -I "$D/versions.py" restore "$version" "$W/$version"
done
X="$W/x5/v2/gates/results"
cd "$W/transition1/v2"
sbcl --script "$D/natural-check.lisp" "$X/b1901/h01.sexp" "$X/b2919/h01.sexp" > "$W/natural.tsv"
cmp "$D/results/transitions/natural.tsv" "$W/natural.tsv"
sbcl --script "$D/movement-check.lisp" > "$W/movement-check.txt"
cmp "$D/results/movement/movement-check.txt" "$W/movement-check.txt"
cd "$R"
python3 -I "$D/transition.py" "$W/transitions" --work "$W" --compare "$D/results/transitions" > "$W/transitions.tsv"
python3 -I "$D/carrier-data.py" "$W/carrier-data"
for method in carriers movement; do
  python3 -I "$D/$method.py" "$W/$method" "$W/carrier-data" --work "$W" \
    --compare "$D/results/$method" > "$W/$method.tsv"
done
python3 -I "$D/uniform.py" "$W/uniform" --work "$W" --stream "$W/school-data/stream.sexp" \
  --carrier "$W/carrier-data" --compare "$D/results/uniform" > "$W/uniform.tsv"
```

The Python readers compare per-task results including costs and programs, ignoring CPU timings. `transition1` includes hooks for exact transitions and the first position experiment. Its observer pays on an independent ledger so that each reuse can be checked against direct execution. `uniform1` includes the typed proof and position table in the kernel. `uniform.py` also checks its proposal experiments against the earlier archive. The `closure` arm makes the implementations of higher-order dependencies available while keeping their names out of the ground grammar. The `proposal` arm restricts both to ground names. They differ on one active dictionary. The `movement` study separately retains every incoming edge at the shortest depth. It runs a deliberately narrower grammar, and examines ties without advice from an oracle.


## X4 and the projection trial

Use the `x7` freeze above. The projection driver makes a private copy. It checks every edit site. The summary first pairs the audit files with the newer files and then compares treatments under the same build.

```bash
cd "$R"
for suite in x4 lifted; do
  for arm in early wake projected; do
    python3 -I "$D/projection.py" "$suite" "$arm" --kernel "$W/x7/v2" --out "$W/proj"
    f="$suite-$arm.txt"
    diff <(cut -d' ' -f1-5,7- "$W/proj/$f") <(cut -d' ' -f1-5,7- "$D/results/$f")
  done
done
grep 'Requests, positions' "$W/proj/"*projected.log
python3 -I "$D/compare.py" | cmp - "$D/results/transitions.txt"
```

Field six is elapsed time. A second replay matched every other field on all six files.


## Typing a learned higher-order operation

Restore `uniform1`, `place1`, `sub1`, `scheme2` and `inputs1` with the commands above and use the archived two initial X5 checkpoints. The preliminary inference check runs the prototype in an isolated kernel. Inference for the measured kernel runs is in `v2/schemes.lisp`. There are 24 conditions per main version, including four oracle policies. The extra valuation probes run once each.

```bash
cd "$R"
X=$W/x5/v2/gates/results
S=$W/typed
mkdir -p "$S"
python3 -I "$D/scheme-data.py" "$S/cases" | cmp - "$D/results/schemes/input.txt"
(cd "$W/uniform1/v2" && sbcl --script "$D/scheme-check.lisp" check) | cmp - "$D/results/schemes/inference.txt"
(cd "$W/uniform1/v2" && sbcl --script "$D/path-count.lisp") | cmp - "$D/results/schemes/before.txt"
(cd "$W/place1/v2" && sbcl --script "$D/path-count.lisp") | cmp - "$D/results/schemes/after.txt"
for pair in uniform1:schemes place1:schemes-priced scheme2:schemes-live; do
  snap=${pair%:*}
  result=${pair#*:}
  script=scheme-run.lisp
  if [[ $snap = scheme2 ]]; then script=scheme-kernel.lisp; fi
  python3 -I "$D/scheme-summary.py" "$S/cases" "$S/$result" --initial "$X" \
    --run "$W/$snap/v2" --script "$script" --compare "$D/results/$result"
done
python3 -I "$D/scheme-delta.py" "$S/schemes" "$S/schemes-priced" | cmp - "$D/results/schemes-priced/change.txt"
python3 -I "$D/scheme-identity.py" "$S/schemes-priced" "$S/schemes-live" | cmp - "$D/results/schemes-live/change.txt"
```

For each panel `rows.tsv.xz` retains the examples' identifiers, status, program, ordinary and longer verdicts, rounds, costs and charges for questions. `setup.txt.xz` gives acquisition once per condition, then the actual name map and specialization cost per signature. The comparison excludes CPU time. It verifies corresponding names by discovered source and index among its occurrences at this signature, even when the spelling of the allocated name changes.


### Placement and argument composition

Continue with `S`, `W`, `D` and `X` from above. Restore `sub1`, `inputs1`, `inputs2` and `inputs3`, as well as `scheme2`. The outputs of a run can share one prefix provided that each comparison immediately follows its run. Supply is an experiment option in the frozen prototypes. The `live` arm sets an explicit field of the scope policy. No environment variable controls the kernel implementation.

```bash
for pair in sub1:sites1 scheme2:sites2; do
  snap=${pair%:*}
  site=${pair#*:}
  script=scheme-run.lisp
  ref=schemes-priced
  if [[ $snap = scheme2 ]]; then script=scheme-kernel.lisp; ref=schemes-live; fi
  python3 -I "$D/scheme-placements.py" "$S/cases" "$S/$ref" "$S/$site" \
    --initial "$X" --run "$W/$snap/v2" --script "$script" --compare "$D/results/$site"
done
python3 -I "$D/scheme-identity.py" "$S/sites1" "$S/sites2" | cmp - "$D/results/sites2/change.txt"
(cd "$W/scheme2/v2" && sbcl --script "$D/composition-sources.lisp" "$X"/b{1901,2919}/h01.sexp) > "$S/sources.tsv"
cmp "$S/sources.tsv" "$D/results/schemes-live/sources.tsv"
python3 -I "$D/composition-data.py" "$S/cross" | cmp - "$D/results/composed1/input.txt"
for stage in supplies composed; do
  base=$S/cases
  ref=(--reference "$S/sites2")
  before=$S/sites2
  count=137
  if [[ $stage = composed ]]; then
    base=$S/cross
    ref=()
    before=$S/composed1
    count=332
  fi
  for j in 1 2 3; do
    opts=("${ref[@]}")
    case "$j" in
      2) opts+=(--against "$S/${stage}1" --policy reserve late) ;;
      3) opts=(--against "$S/${stage}1" --policy live --no-stats) ;;
    esac
    python3 -I "$D/composition.py" "$base" "$S/$stage$j" "${opts[@]}" \
      --initial "$X" --run "$W/inputs$j/v2" --compare "$D/results/$stage$j"
  done
  python3 -I "$D/composition-check.py" "$S/${stage}1" "$S/${stage}3" | cmp - "$D/results/${stage}3/change.txt"
  python3 -I "$D/composition-credit.py" "$S/sources.tsv" "$before" "$S/credit$count" "$S/${stage}1" "$S/${stage}2"
  diff -r "$S/credit$count" "$D/results/credit$count"
done
```

`proposed` counts extra assignments before constraints. `opened` counts attempts. `evaluations` and `hits` count completed shared-column lookups. An interrupted lookup can leave a difference of one. `indirect` and `direct` are surviving goals, including the subset for which a term will never be found. In the credit files `roles` means the number of gains containing an actual call on the transformed input. The two sides of the binary comparisons are defined by the reference recipe. The `x` column records the actual leaf in the returned term. The extent to which the presence of a name caused a given result would require separate leave-one-out trials.


### Transfer from the saved workshop

Restore `inputs4`, `history1`, `history2` and the four original X5 runs as above. Use the `cross` data from the preceding section, the fixed `X` pointing to the original scored directories, and a new directory for the scoring copies. The main driver first checks the archival and current representations. Use the copied states only with `native`. The other views read the saved programs in the originals. The frozen pilot loads `joint.lisp` for the four additional modes. Under `history2`, `archive-options` selects through the kernel's own `dictionary-proposals`. No record from `composed1` or `composed3` is used for training. They supply baseline comparisons at analysis time.

```bash
cd "$R"
Q=$D/results/checkpoint
Z=$W/history
mkdir -p "$Z"
cp "$S"/cross.{sexp,json} "$Z"
python3 -I "$D/history.py" "$Z/cross" "$Z/control" --initial "$X" \
  --run "$W/history1/v2" --old "$W/x5/v2" --kernel4 "$W/inputs4/v2" --compare "$Q"
states=()
for k in b1901 b2919 t1901 t2919; do
  for h in 01 10; do
    states+=("$k-$h" "$X/$k/h$h.sexp")
  done
done
(cd "$W/history1/v2" && sbcl --dynamic-space-size 8000 --script "$D/width.lisp" "${states[@]}") |
  cmp - "$Q/width.tsv"
for pair in history1:priced:joint history2:priced-live:live; do
  build=${pair%%:*}
  suffix=${pair#*:}
  dest=${suffix%:*}
  cd "$W/$build/v2"
  sbcl --script "$D/joint-reference.lisp" | cmp - "$Q/reference.txt"
  sbcl --dynamic-space-size 8000 --script "$D/joint-check.lisp" "${states[@]}" |
    cmp - "$Q/${suffix#*:}.tsv"
  python3 -I "$D/history.py" "$Z/cross" "$Z/$dest" --initial "$X" \
    --run "$W/$build/v2" --joint "$Q" --compare "$D/results/$dest"
done
python3 -I "$D/compare-prices.py" "$Q" "$Z/priced" "$Z/priced-live" |
  cmp - "$Q/change.txt"
(cd "$W/history2/v2" && sbcl --script gates/x6.lisp) | cmp - "$Q/x6.log"
```

In the width study `best` includes charging the initial corpus again at the new width. `conditional` omits that charge. In the joint comparison `previous` is the cost of actually encoding the previous greedy choices together. The proposed code charges every definition against the vocabulary before its insertion. `extra-bits` estimates keeping the additional type variants in a separate proposal store that refers only to the initial scope. It does not cover an index into this store. `selection-cost` is the dictionary component of the ledger. `typing` is from a separate measurement. In the integrated check it includes a second selection so the actual API can be checked against the codec. Use `activation` and `cost` in the transfer summaries for what the measured search paid. Timing fields are observational.


### Choosing what transfers

Continue with `R`, `W`, `D`, `X`, `S` and `Z` above. The baseline uses the first-hour states in `X`. The deployed view also needs the verified scoring copies in `$Z/scoring-copies`. Different views of a checkpoint use distinct processes. The jobs option below controls simultaneous processes. Set it lower for smaller machines. If running these parts alone, generate the two independent directories `replica-data` and `school-data` as at the start. See `history.py` above to construct the scoring copies.

```bash
cd "$R"
for build in join1 views1 bounds1 steps1; do
  python3 -I "$D/versions.py" restore "$build" "$W/$build"
done
E=$W/selection
mkdir -p "$E"
python3 -I "$D/archive-return.py" "$E/x5" "$E/typed" "$E/back" \
  --run "$W/history2/v2" --copies "$Z/scoring-copies" --initial "$X" --inputs "$S" \
  --jobs 4 --compare "$D/results/back"
python3 -I "$D/joined.py" "$E/back" "$E/combined-x5" "$E/combined-typed" "$E/joined" \
  --run "$W/join1/v2" --initial "$X" --inputs "$S" --jobs 4 --compare "$D/results/joined"
python3 -I "$D/choice.py" "$E/back" "$E/features" "$E/fit" "$E/choose" \
  --run "$W/history2/v2" --initial "$X" --inputs "$S" --compare "$D/results/choose"
python3 -I "$D/choice.py" "$E/back" "$E/features" "$E/fit-bank" "$E/choose-bank" \
  --run "$W/history2/v2" --reuse-features --base bank --compare "$D/results/choose-bank"
python3 -I "$D/orders-data.py" "$W/replica-data" "$W/school-data" "$E/new"
python3 -I "$D/orders.py" "$E/back" "$E/choose" "$E/new" "$E/static" "$E/live" "$E/orders" \
  --static-kernel "$W/join1/v2" --live-kernel "$W/views1/v2" --cross "$S/cross.sexp" \
  --initial "$X" --copies "$Z/scoring-copies" --jobs 4 --compare "$D/results/orders"
python3 -I "$D/bounded.py" "$E/reach" "$E/bounded" --run "$W/bounds1/v2" \
  --initial "$X" --jobs 4 --compare "$D/results/bounded"
```

The first command family uses `archive-model.lisp` and the readers in `archive-panels.lisp`. The retained option in its last branch is only used with `join1` or later. The `--compare` checks exclude `cpu-us`. `joined.py` reads the X5 generator and source index offline only for the exchange sensitivity analysis. `choice.py` calls `choice-scan.lisp` to inspect the original training signatures and the given observations, then `choice-fit.lisp` on training labels and unlabeled questions. `actions.tsv.xz` has one row per question. In the cost sheet, `before` names the other view. The alternate is always `archive`. `repeated` subtracts ongoing costs, `net` also subtracts acquisition. Use the `all` panel for the cost of a single deployment over both sources. One-time charges for individual panels cannot simply be summed.

`orders.py` invokes `orders-learn.py` to recreate the 24 masked training profiles and signed gains for each state. Only those small files enter `learn-scope-choice`. The `direct` treatment does not read those files. The other two choices in the live replay test are labeled `x5` and `typed` in the decision file, identifying the original panels. `orders` is the identical learned policy on the new panel. `costs.tsv` includes fitting in `acquisition` for that policy. Do not add the diagnostic `fit` field a second time.

`bounded-reference.lisp` checks operator reachability independently of value evaluation. The driver `bounded.lisp` checks complete searches on real inputs. The old streaming code and each candidate filter see the same task and ledger limit. The full source of each filter is restored with the corresponding frozen kernel.


### Scheduler and transfer profiles

The two [profiles](results/profiling/profile.tsv) use SBCL's statistical profiler. Sample percentages, CPU and allocation are observations. The comparison checks the programs, outcomes and prices. Continue after the preceding section.

```bash
python3 -I "$D/orders.py" "$E/back" "$E/choose" "$E/new" "$E/static-fast" "$E/live-fast" "$E/orders-steps1" \
  --static-kernel "$W/steps1/v2" --live-kernel "$W/steps1/v2" --cross "$S/cross.sexp" \
  --initial "$X" --copies "$Z/scoring-copies" --jobs 4 --compare "$D/results/orders"
python3 -I "$D/profile-orders.py" "$E/before" "$E/after" "$E/profiles" --run "$W" \
  --initial "$X" --copies "$Z/scoring-copies" --orders "$E/orders" --measured "$E/orders-steps1" \
  --compare "$D/results/profiling"
```

### Conflict intersections and input contracts

Reuse `W/value-support` from the ARC development diagnostic and its `confirm` kernel. Restore `masks2` for the full searches. The diagnostic uses the same original source with [the added enumerator](separation-masks.lisp). The [mask test](mask-reference.lisp) also runs directly under `masks2`. `array-search.py` compares all 6,216 ordered records excluding CPU. It gives wins, losses and changes for each view against `factor` under the ordinary contract, including when the compared view declares the rectangular domain.

```bash
cd "$R"
python3 -I "$D/versions.py" restore masks2 "$W/masks2"
python3 -I "$D/support-masks.py" "$W/raw-masks" "$W/masks" --run "$W/value-support" \
  --kernel "$W/confirm/v2" --compare "$D/results/masks"
cd "$W/masks2/v2"
sbcl --script "$D/mask-reference.lisp" | cmp - "$W/masks/reference.txt"
python3 -I "$D/array-search.py" "$W/raw-arrays" "$W/masks" --run "$PWD" --jobs 4 \
  --compare "$D/results/masks"
args=()
for arm in cold pullback cold-rect pullback-rect factor factor-rect factor-scan factor-direct; do
  name=masks2-$arm-develop
  python3 -I gates/arc1.py --source "$ARC_TRAINING" --arm "$arm" --out "$W/masks/$name" \
    --limit 200 --jobs 1 --split develop --budget 20000000
  python3 -I "$D/arc-evidence.py" --equivalent "masks2=$D/results/masks/$name" "masks2=$W/masks/$name"
  args+=("masks2=$W/masks/$name")
done
python3 -I "$D/arc-evidence.py" "${args[@]}" > "$W/masks/development.tsv"
```

The reported ARC CPU column varies. `--equivalent` checks task outcomes against the archive. `masks1` was an interim build with the old split signature. It failed on conditional examples before the complete rerun using `masks2`.


For ordinary charts, use the `x7` restore for inputs and `masks2` for all solver and gate code. The driver adapts the battery reader to the lifted set as in `projection.py`, supplies the requested conflict setting, and runs early and wake separately.

```bash
cd "$R"
python3 -I "$D/ordinary.py" "$W/ordinary" "$W/masks" --data "$W/x7/v2" --run "$W/masks2/v2" \
  --jobs 4 --compare "$D/results/masks"
```


### Extent dependencies and shared index expressions

These experiments continue with the same development split and data. The archived versions hold several alternative schedules. Only an explicitly selected schedule changes the original search. Run the following in the same shell after restoring `masks2`.

```bash
cd "$R"
for v in wide1 wide2 wide3 wide4 wide5; do
  python3 -I "$D/versions.py" restore "$v" "$W/$v"
done
python3 -I "$D/address-size.py" "$W/width-raw" "$W/wide" --data "$W/value-support" \
  --run "$W/masks2/v2" --compare "$D/results/wide"
cd "$W/wide4/v2"
sbcl --script "$D/balanced-indices.lisp" | cmp - "$D/results/shifted/index-programs.txt"

cd "$R"
function repeat_array_search {
  local label=$1 version=$2
  shift 2
  python3 -I "$D/array-search.py" "$W/raw-$label" "$W/$label" --jobs 3 \
    --run "$W/$version/v2" --compare "$D/results/$label" "$@"
}
repeat_array_search wide wide1 --arms factor factor-rect factor-wide factor-wide-rect
for pair in 'moving wide2' 'coupled wide3'; do
  read -r group version <<<"$pair"
  if [[ $version == wide2 ]]; then
    options=(factor factor-wide factor-fixed factor-axis factor-layered)
  else
    options=(factor factor-common factor-aligned factor-union factor-local)
  fi
  repeat_array_search "$group" "$version" --panels moving --arms "${options[@]}"
  repeat_array_search "${group}20" "$version" --panels moving --arms "${options[@]}" --modes batch --budget 20000000
done
repeat_array_search coupledBase wide3 --panels value --arms factor factor-common factor-aligned factor-union factor-local
python3 -I "$D/moving-results.py" "$W" "$W/coupled/breakdown.tsv" --compare "$D/results/coupled/breakdown.tsv"
options=(factor factor-fixed factor-local factor-union factor-dependency)
repeat_array_search shifted wide4 --panels shifted --arms "${options[@]}" "${options[@]/%/-rect}"
repeat_array_search shifted20 wide4 --panels shifted --arms "${options[@]}" --modes batch --budget 20000000
python3 -I "$D/moving-results.py" "$W" "$W/shifted/breakdown.tsv" --task shifted --releases shifted \
  --by-contract --compare "$D/results/shifted/breakdown.tsv"
python3 -I "$D/moving-results.py" "$W" "$W/shifted/axes.tsv" --task shifted --releases shifted \
  --by-contract --reference factor-local --compare "$D/results/shifted/axes.tsv"
```

To repeat the grid comparisons, keep `ARC_TRAINING` pointing at the original 400 training files. The outputs are large and CPU measurements vary. Each `--equivalent` compares every deterministic column and verifies the version and input manifests. The first arm listed within a version is the reference in the archived grid table.

```bash
function repeat_address_study {
  local v=$1 group=$2 workers=$3
  shift 3
  local args=() path arm
  mkdir -p "$W/$group"
  cd "$W/$v/v2"
  for arm in "$@"; do
    path=$v-$arm-develop
    python3 -I gates/arc1.py --source "$ARC_TRAINING" --out "$W/$group/$path" \
      --arm "$arm" --split develop --limit 200 --jobs "$workers" --budget 20000000
    python3 -I "$D/arc-evidence.py" --equivalent "$v=$D/results/$group/$path" "$v=$W/$group/$path"
    args+=("$v=$W/$group/$path")
  done
  python3 -I "$D/arc-evidence.py" "${args[@]}" > "$W/$group/development.tsv"
  cd "$R"
}
repeat_address_study wide1 wide 2 factor factor-rect factor-wide factor-wide-rect
repeat_address_study wide2 larger 1 factor factor-rect factor-wide factor-wide-rect factor-fixed factor-fixed-rect factor-axis factor-axis-rect factor-layered factor-layered-rect
repeat_address_study wide3 coupled 1 factor-common factor-common-rect factor-aligned factor-aligned-rect factor-union factor-union-rect factor-local factor-local-rect
```


### Coupled index search and survival after a counterexample

Continue after `repeat_array_search` and `repeat_address_study` have been defined. `wide5` tests ordering, `carry1` adds the review experiment, `carry2` has the non-array runner. `coupled1` holds the integrated proposal. `coupled2` changes only the handling of empty output axes in that mode and its tests. `coupled3` also limits the initial search by the account balance after input validation. `-carry` applies in batch mode and enables `:reuse`. `-rect` declares the positive rectangular domain. Process time varies.

```bash
cd "$R"
for v in carry1 carry2 coupled1 coupled2 coupled3; do
  python3 -I "$D/versions.py" restore "$v" "$W/$v"
done
options=(factor-dependency factor-free factor-balanced factor-ranked)
repeat_array_search balance wide5 --baseline factor-dependency --panels shifted --arms "${options[@]}" --modes batch blind
repeat_array_search balance20 wide5 --baseline factor-dependency --panels shifted --arms "${options[@]}" --modes batch --budget 20000000
python3 -I "$D/moving-results.py" "$W" "$W/balance/breakdown.tsv" --task shifted --releases shifted balance \
  --reference factor-dependency --compare "$D/results/balance/breakdown.tsv"
options=(factor-dependency factor-dependency-carry factor-ranked factor-ranked-carry)
repeat_array_search carry carry1 --baseline factor-dependency --panels shifted value moving --arms "${options[@]}" --modes batch
repeat_array_search carry20 carry1 --baseline factor-dependency --panels shifted --arms "${options[@]}" --modes batch --budget 20000000

options=(factor-coupled factor-coupled-carry)
repeat_array_search coupled1-2-batch coupled1 --baseline factor-coupled --panels shifted value moving --arms "${options[@]}" --modes batch
for v in coupled1 coupled2 coupled3; do
  if [[ $v == coupled3 ]]; then options+=(factor-coupled-rect factor-coupled-rect-carry); fi
  repeat_array_search "$v-20-batch" "$v" --baseline factor-coupled --panels shifted --arms "${options[@]}" --modes batch --budget 20000000
  options2=(factor-coupled factor-coupled-rect)
  if [[ $v != coupled3 ]]; then
    repeat_array_search "vanishing${v#coupled}-2-blind" "$v" --baseline factor-coupled --panels vanishing --arms "${options2[@]}" --modes blind
  fi
  repeat_array_search "vanishing${v#coupled}-2-batch" "$v" --baseline factor-coupled --panels vanishing --arms "${options2[@]}" "${options2[@]/%/-carry}" --modes batch
done

cd "$W/coupled1/v2"
env LL2_REVIEW_FITS=1 sbcl --dynamic-space-size 6000 --script "$D/shifted-transfer.lisp" factor-coupled 20000000 carry \
  >"$W/extra.tsv" 2>"$W/coupled1-20-batch/ambiguity.tsv"
cmp "$W/coupled1-20-batch/ambiguity.tsv" "$D/results/coupled1-20-batch/ambiguity.tsv"
cd "$W/coupled2/v2"
sbcl --script "$D/precheck.lisp" | cmp - "$D/results/contracts/precheck-before.txt"
cd "$W/coupled3/v2"
sbcl --script "$D/precheck.lisp" | cmp - "$D/results/contracts/precheck-after.txt"

cd "$W/carry2/v2"
for panel in catalog stream; do
  for n in 3 5 10; do
    for mode in counterexample batch; do
      for arm in fresh reuse; do
        extra=()
        if [[ $arm == reuse ]]; then extra+=(--reuse); fi
        sbcl --dynamic-space-size 6000 --script gates/cegis.lisp "$mode" 5000000 "$n" "$panel" "${extra[@]}" \
          >"$W/carry/carry2-$panel-$n-$mode-$arm.sexp"
      done
    done
  done
done
cd "$R"
python3 -I "$D/carry.py" "$W" "$W/carry/pairs.tsv"
cmp "$W/carry/pairs.tsv" "$D/results/carry/pairs.tsv"
repeat_address_study coupled1 axes2 1 factor factor-rect factor-coupled factor-coupled-rect
```

`carry.py` also works directly on the archive. Run `python3 -I "$D/carry.py" "$D/results" "$W/from-archive.tsv"`. Rows with `empty-` and `vanishing-` compare the change in treatment of empty outputs. In those rows the fresh and reuse columns denote the earlier and later release. The other rows compare search with and without hypothesis reuse. In the disagreement file the first five columns identify the case. The sixth gives the number of searches. Each contract then contributes the zero-based first disagreement or `nil`, followed by the number of differing pairs with two defined values, a fault on the left only, a fault on the right only, or two faults. The last two fields print the original terms. All 200 probes per contract were evaluated even after a disagreement.


### Relations on unknown calls

Reuse the recovered primary X5 states at `$X` and the mixed workload at `$E/new` from the scope experiments. `$X` contains `b1901/h01.sexp` and the three other original states. `follow-directA` is used here solely as a code version. The observer gets the four primary states. The data used to restore that version have no role in the comparisons. Build `contexts-data` as for the recurring pairs. Create `confirm-data` only once if also running the confirmation there.

```bash
cd "$R"
python3 -I "$D/recurrence.py" v2/gates/results/tasks "$W/replica-data" "$W/school-data" "$W/confirm-data" \
  --seed 2026121381 --exclude "$W/contexts-data/"{directA,directB,indirectA,indirectB}
python3 -I "$D/versions.py" restore follow-directA "$W/follow-directA" --replica "$W/confirm-data/directA"
for v in relations2 observe1; do
  python3 -I "$D/versions.py" restore "$v" "$W/$v"
done

for pair in 'follow-directA response' 'observe1 observed'; do
  read -r version output <<<"$pair"
  cd "$W/$version/v2"
  sbcl --script "$D/response-check.lisp" | cmp - "$D/results/$output/check.txt"
  sbcl --script "$D/response-joins-check.lisp" | cmp - "$D/results/$output/joins.txt"
done
cd "$R"
function compare_responses {
  local name=$1 sample=$2 source=$3 driver=$4
  shift 4
  mkdir -p "$W/$name"
  python3 -I "$D/responses.py" "$sample" "$W/raw-$name" "$W/$name" --script "$driver" \
    --states "$X" --run "$W/$source/v2" --jobs 4 --modes "$@" --compare "$D/results/$name"
}
compare_responses response "$E/new" follow-directA response-study.lisp execute replay project
compare_responses response2 "$E/new" follow-directA response-study.lisp project pairs join
compare_responses response3 "$E/new" follow-directA response-study.lisp pairs prefix sparse phased
compare_responses relations "$E/new" relations2 relations.lisp direct scope existing linear order
compare_responses observed "$E/new" observe1 relations.lisp direct full site

python3 -I "$D/response-data.py" "$W/replica-data" "$W/school-data" "$E/new" "$E/challenge" \
  | cmp - "$D/results/rfresh/panel.txt"
cmp "$E/challenge.json" "$D/results/rfresh/tasks.json"
compare_responses rfresh "$E/challenge" observe1 relations.lisp direct scope existing full site

for set in relations observed rfresh; do
  version=observe1
  sample=$E/new
  if [[ $set == relations ]]; then version=relations2; fi
  if [[ $set == rfresh ]]; then sample=$E/challenge; fi
  python3 -I "$D/recompile.py" "$sample" "$W/$set" "$W/$version/v2" "$X" \
    "$W/rechecked-$set" "$W/$set" --compare "$D/results/$set"
done
```

The first three experiments use the isolated grammar in `response.lisp` and `response-join.lisp`. For those, `checked` in the last few cost fields is work spent on concrete parent checking. The number right is in `right`. Aggregate `total` adds review to the search cost. `setup` is a cumulative counter on each raw row. Use the maximum per state and method, as the summary does. In `relations` the last two arms differ only in price. The earlier prototype `relations1` missed a route number during the initial integration check. No result above uses it. `observe1` contains the integrated kernel. Its two indexed methods are tested against the original equations and ordering. The earlier version runs two additional baselines. `recompile.py` loads the original named operations in a separate process, parses every published solution, runs the given examples and recomputes the independent verdict and judge cost. The index of a failing check starts at zero.

### Feedback after transfer

Keep the same two input panels, original states and `observe1`. The offline analysis matches the earlier blind programs where the combined budget permits. Only the new score samples are independent of both induction and the finite feedback. The `prior` columns diagnose failures under the earlier judge.

```bash
cd "$R"
python3 -I "$D/feedback-data.py" "$E/new" "$E/challenge" "$E/feedback" | cmp - "$D/results/feedback/panel.txt"
python3 -I "$D/feedback.py" "$E/feedback" "$W/raw-feedback" "$W" "$W/feedback" \
  --run "$W/observe1/v2" --states "$X" --jobs 4 --compare "$D/results/feedback"
```


### Confirming the recurrence experiment

Start with the `confirm-data` generated under “Relations on unknown calls”. The first commands recover the 24 runs from their archives, execute the probes again, reconstruct prices and compare the paired reports byte for byte. The restart test uses one restored tree. Use empty output directories.

```bash
cd "$R"
python3 -I "$D/bare-pairs.py" "$W/confirm-data" "$W/bare-confirm.sexp"
python3 -I "$D/cycle-check.py" "$W/check-follow" "$W/confirm-data" \
  --tags same2 price2 local2 --repeat "$W/bare-confirm.sexp"
python3 -I "$D/section-results.py" "$W/check-follow" "$W/confirm-table" --restored \
  --compare "$D/results/recurrence/confirm"
python3 -I "$D/test_restart.py" --tree "$W/check-follow/local2/local2-indirectA" "$W/restart-sections" \
  --stop 337 --steps 625 --packed --split --admission witness-first --acquisition roots --sections gross
```

For a full retraining use the following instead of restoring the runs. In this example `follow-directA` is already available from the earlier commands. The three output prefixes are just labels.

```bash
cd "$R"
for side in directB indirectA indirectB; do
  python3 -I "$D/versions.py" restore "follow-$side" "$W/follow-$side" --replica "$W/confirm-data/$side"
done
for pair in 'same2 off' 'price2 net' 'local2 gross'; do
  read -r run rule <<<"$pair"
  mkdir "$W/$run-probes"
  for side in directA directB indirectA indirectB; do
    cd "$W/follow-$side/v2"
    for seed in 10193 12409; do
      r=gates/results/$run$seed
      python3 -I gates/x5.py --out "$r" --seed "$seed" --staged --packed --split \
        --admission witness-first --acquisition roots --sections "$rule"
      python3 -I gates/x5-score.py "$r" --checkpoint pass1 --arms cold library full --skip-ablations --jobs 1
      python3 -I gates/x5-score.py "$r" --checkpoint state --arms library full --jobs 1
      for phase in pass1 state; do
        sbcl --script "$D/bare-pairs.lisp" "$r/$phase.sexp" "$W/bare-confirm.sexp" \
          > "$W/$run-probes/$side-$seed-$phase.tsv"
      done
    done
  done
  python3 -I "$D/recurrence-report.py" "$W/follow" "$W/$run-probes" "$W/$run-report" \
    --tag "$run" --seeds 10193 12409
done
python3 -I "$D/section-results.py" "$W/follow" "$W/retrained-confirm"
```

`section-log.lisp` reads each committed entry and its support. An omission loss concerns a checked answer that actually called the named definition. An own-family comparison chooses between the two runs by the test generator's family, solely for scoring. The training column sums both training bills. `exposure.tsv` in the three report folders also covers disjoint subsets. `confirm/intervention.tsv` compares the proposal rules on matched tasks.

### Sharing the problems left by a consumer

Use the previous `compare_responses` function with the same `$X`, `$E` and `$W`. The 384-task panel, `observe1` and comparisons in `$W/rfresh` should already exist. The cleaned implementation always gives the `site` arm the sharing and child policy when relations are enabled. The older frozen implementations distinguish the controls. Run the two price probes in separate processes.

```bash
cd "$R"
for v in group1 child2 isolate1 pool1 observe2 coupledPrice; do
  python3 -I "$D/versions.py" restore "$v" "$W/$v"
done
cd "$W/observe1/v2"
sbcl --dynamic-space-size 6000 --script "$D/time-relation.lisp" b1901 "$X/b1901/h01.sexp" \
  "$E/challenge.sexp" 3000000 309 288 2 4 7 16 24 38 46 57 113 149 249 | cmp - "$D/results/frames/profile.tsv"
cd "$W/group1/v2"
sbcl --script "$D/frame-check.lisp" | cmp - "$D/results/frames/check.txt"
for pair in 'observe2 before' 'coupledPrice after'; do
  read -r version when <<<"$pair"
  cd "$W/$version/v2"
  sbcl --script "$D/price-roles.lisp" | cmp - "$D/results/frames/roles-$when.txt"
done
cd "$R"
compare_responses frames "$E/challenge" group1 relations.lisp site frame both quick
compare_responses subcalls "$E/challenge" child2 relations.lisp both augment native
for tag in isolate1 pool1; do
  compare_responses "$tag" "$E/challenge" "$tag" relations.lisp augment
done
python3 -I "$D/frame-compare.py" "$W" "$E/challenge" "$W/subcalls" --extra isolate1 pool1 \
  --compare "$D/results/subcalls"
python3 -I "$D/body-data.py" "$E/nested" | cmp - "$D/results/nested/panel.txt"
cmp "$E/nested.json" "$D/results/nested/tasks.json"
compare_responses nested "$E/nested" pool1 relations.lisp direct site both augment
compare_responses integratedNested "$E/nested" observe2 relations.lisp site
compare_responses integratedFresh "$E/challenge" observe2 relations.lisp site
python3 -I "$D/body-effects.py" "$W" "$E/nested" "$W/nested" --compare "$D/results/nested"
for pair in 'frames group1' 'subcalls child2' 'isolate1 isolate1' 'pool1 pool1' 'nested pool1'; do
  read -r tag version <<<"$pair"
  sample=$E/challenge
  if [[ $tag == nested ]]; then sample=$E/nested; fi
  python3 -I "$D/recompile.py" "$sample" "$W/$tag" "$W/$version/v2" "$X" "$W/recheck-$tag" \
    "$W/$tag" --compare "$D/results/$tag"
done
```

The proof of equality of controls covers the common fields except elapsed CPU. `time-relation.lisp` times nested calls inclusively in cells. Those costs overlap. The additional counts in the prototype columns measure aligned or permuted table reuse, complete empty hits, ordinary child searches, returned bodies and parent replay attempts using them. `price-roles.lisp` loads the regression fixture from the workspace's test sources. The two older versions it runs against have the same registry in a clean process.

### X5 service and old guard decisions

Use the four verified primary runs under `X` and the exports at `Z/scoring-copies` from the history comparison. The same generated files supply the panel in all three copies of the solver. Each job gets its own Lisp process. `child1` is the build before correcting the price of `if` in an ordinary answer. The 23,040 decisions from that version agreed with `child2` on every field except timing. The first iteration below verifies that repeat. The comparison with `results/service` suffices for a single run on `child2`.

```bash
cd "$R"
python3 -I "$D/versions.py" restore child1 "$W/child1"
T=$R/v2/gates/results/tasks
for n in 1 2; do
  python3 -I "$D/service.py" "$X" "$Z/scoring-copies" "$W/child$n/v2" "$W/calls$n" --jobs 4
  python3 -I "$D/service-report.py" "$W/calls$n" "$T" "$D/results" "$W/serve$n" \
    --compare "$D/results/service"
done
C=$W/compatible
mkdir "$C" "$W/old-panel"
for k in b2919 t2919; do
  old=$X/$k/h10.sexp
  (cd "$W/x5/v2" && sbcl --dynamic-space-size 6000 --script "$D/legacy-features.lisp" "$k-10" \
    "$old" "$old") >"$C/$k-10.old" 2>"$C/$k-10.oldlog"
  (cd "$W/child2/v2" && sbcl --dynamic-space-size 6000 --script "$D/legacy-features.lisp" "$k-10" \
    "$old" "$Z/scoring-copies/$k-10.sexp" "$C/$k-10.sexp") >"$C/$k-10.new" 2>"$C/$k-10.newlog"
  cmp "$C/$k-10.old" "$C/$k-10.new"
done
python3 -I "$D/legacy-results.py" "$C" "$W/feature-control"
python3 -I "$D/service.py" "$X" "$C" "$W/child2/v2" "$W/restricted" --jobs 2 \
  --keys b2919 t2919 --hours 10 --modes deployed serving
cp "$Z/scoring-copies/"*.sexp "$W/old-panel/"
cp "$C/"*-10.sexp "$W/old-panel/"
python3 -I "$D/service.py" "$X" "$W/old-panel" "$W/observe2/v2" "$W/pooled" \
  --modes deployed serving augment --jobs 4
python3 -I "$D/legacy-results.py" "$C" "$W/legacy" --raw "$W/calls2" --states "$X" \
  --results "$D/results" --tasks "$T" --copies "$W/restricted" --pooled "$W/pooled" \
  --compare "$D/results/legacy"
```

An old state cannot just be resumed under a newer kernel. Both versions rebuild the vocabulary from its recorded definitions. The legacy driver checks that entries and their two memberships agree, then tests the old predicates on the old and current feature vectors. The two additional exports live only under `C`. Eligibility is the comparison against the original word identity. Even an exact comparison of these 480 signatures is evidence only on this panel. The script never changes the training artifact.

The unadjusted deployment and all transfer views are in `results/service/decisions.tsv.xz`. The four replacement columns are in `results/legacy/copies.tsv.xz`. `with-guards.tsv` incorporates them. In `pooled.tsv` the extra transfer comparisons against `site` or `both` continue to refer to the same detailed diagnostic controls. `allowance.tsv` compares a pooled arm against the corresponding single-question allowance on the same state and method. The three counters common to both builds are charged observation work, typed placements and checks of a parent. The integrated build has no counters for reuse or ordinary child searches.


Two further runs cross extended types with the relation solver. Use `child2` in both cases to keep all four conditions on the same accounting scheme. This comparison does not enable learned guidance.

```bash
python3 -I "$D/service.py" "$X" "$Z/scoring-copies" "$W/child2/v2" "$W/serve-factor" \
  --jobs 2 --modes scope existing
python3 -I "$D/service-factor.py" "$W/serve-factor" "$D/results/service" "$W/serve-effects" \
  --compare "$D/results/service-factor"
```

### Reserved ARC-AGI-1 training tasks

Restore the build here even if you only need it for the contract tests below. The receipt check works without access to ARC. Add `--source "$ARC_TRAINING"` to the report command to verify the original and transformed file hashes as well.

```bash
cd "$R"
python3 -I "$D/versions.py" restore arcHoldout "$W/arcHoldout"
A=$D/results/arc-confirm
python3 -I "$D/arc-variants.py" report "$A" "$W/arc-tables"
for name in comparisons stability cost; do cmp "$W/arc-tables/$name.tsv" "$A/$name.tsv"; done
arms=(cold cold-rect pullback pullback-rect factor factor-rect factor-coupled factor-coupled-rect)
for split in develop reserve; do
  args=()
  for arm in "${arms[@]}"; do args+=("arcHoldout=$A/arcHoldout-$arm-$split"); done
  table=development
  if [[ $split == reserve ]]; then table=confirmation; fi
  python3 -I "$D/arc-evidence.py" "${args[@]}" | cmp - "$A/$table.tsv"
done
```

To repeat the searches, use the local public training set. The two changes of coordinates are applied to each whole problem, including its checking pairs. The solver sees only demonstrations. Each command runs in a fresh process, and `--equivalent` checks all deterministic per-task fields, including the returned programs.

```bash
cd "$W/arcHoldout/v2"
V=$W/arc-runs
python3 -I "$D/arc-variants.py" prepare "$ARC_TRAINING" "$V"
cmp "$V/files.tsv" "$A/files.tsv"
for origin in arcHoldout color transpose; do
  source=$ARC_TRAINING
  splits=(develop reserve)
  modes=("${arms[@]}")
  if [[ $origin != arcHoldout ]]; then
    source=$V/$origin
    splits=(reserve)
    modes=(cold-rect pullback-rect factor-coupled-rect)
  fi
  for split in "${splits[@]}"; do
    for arm in "${modes[@]}"; do
      name=$origin-$arm-$split
      python3 -I gates/arc1.py --source "$source" --arm "$arm" --out "$V/$name" \
        --limit 200 --jobs 1 --split "$split" --budget 20000000
      python3 -I "$D/arc-evidence.py" --equivalent "arcHoldout=$A/$name" "arcHoldout=$V/$name"
    done
  done
done
python3 -I "$D/arc-variants.py" report "$V" "$V" --source "$ARC_TRAINING"
for name in comparisons stability cost; do cmp "$V/$name.tsv" "$A/$name.tsv"; done
```

### A memo hit after repricing

Run from the same restored `arcHoldout/v2` as the last ARC experiment, then from the working kernel. This probe needs no ARC inputs. It uses the test fixture in the working tree in both runs.

```bash
(cd "$W/arcHoldout/v2" && sbcl --script "$D/name-prices.lisp") > "$W/prices-before.txt"
(cd "$R/v2" && sbcl --script "$D/name-prices.lisp") > "$W/prices-after.txt"
for side in before after; do
  cmp "$W/prices-$side.txt" "$D/results/contracts/prices-$side.txt"
done
```

### Input contracts on replay

The same two kernels reproduce the record, support and validation examples.

```bash
(cd "$W/arcHoldout/v2" && sbcl --script "$D/review-contract.lisp") > "$W/domain-before.txt"
(cd "$R/v2" && sbcl --script "$D/review-contract.lisp") > "$W/domain-after.txt"
for side in before after; do
  cmp "$W/domain-$side.txt" "$D/results/contracts/domain-$side.txt"
done
```

### Training and using the relation solver

Use `confirm-data` and the `same2` controls restored at `$W/check-follow/same2/same2-…` above. All scoring uses the common 480 tasks. The four streams differ only after the catalog. The following uses the recorded decisions, event journals, meter repeats, scoring receipts and two diagnostic archives. A fresh run must use separate destinations.

```bash
cd "$R"
I=$D/results/inference
A=$D/results/stage-access
for side in directA directB indirectA indirectB; do
  for tag in inference shared; do
    python3 -I "$D/versions.py" restore "$tag-$side" "$W/$tag-$side" --replica "$W/confirm-data/$side"
  done
  for arm in basic rel shared; do
    tag=inference
    learner=$arm
    if [[ $arm == shared ]]; then tag=shared; learner=rel; fi
    for seed in 10193 12409; do
      r=$W/$tag-$side/v2/gates/results/$learner$seed
      mkdir "$r"
      tar -xJf "$I/archives/$side-$arm$seed.tar.xz" -C "$r"
    done
  done
done
python3 -I "$D/versions.py" restore stageAccess "$W/stageAccess" --replica "$W/confirm-data/directA"
mkdir "$W/meters" "$W/facing" "$W/releases"
tar -xJf "$I/meters.tar.xz" -C "$W/meters"
tar -xJf "$A/scores.tar.xz" -C "$W/facing"
tar -xJf "$I/releases.tar.xz" -C "$W/releases"
F=$W/inference-directA/v2
J=$W/shared-directA/v2
python3 -I "$D/stage-access.py" "$W/inference" "$W/stageAccess/v2" "$W/facing" \
  --confirm "$J" --out "$W/checked-access"
python3 -I "$D/inference.py" "$W/inference" "$W/check-follow/same2/same2" "$W/checked-inference" \
  --shared "$W/shared" --access "$W/checked-access" --meters "$W/meters"
python3 -I "$D/releases.py" "$F" "$J" "$W/releases" --out "$W/checked-releases" --access "$W/facing"
for pair in "access $A" "inference $I" "releases $I/releases"; do
  read -r name source <<< "$pair"
  for file in "$W/checked-$name"/*; do cmp "$file" "$source/$(basename "$file")"; done
done
(cd "$F" && sbcl --script "$D/stage-probe.lisp") > "$W/before.txt"
(cd "$J" && sbcl --script "$D/stage-probe.lisp") > "$W/shared.txt"
for name in before shared; do cmp "$W/$name.txt" "$A/$name.txt"; done
```

To train instead, restore only the source trees and data from the first loop. Leave `gates/results` free of previous runs. For the first two regimes use the `inference` version. The `shared` version exposes the composition names to relational search and accounts for the resulting dependence when testing an admission. Each call to `x5-score.py` finishes before its output is read. The meter run is an independent repeat of the initial enabled treatment.

```bash
mkdir "$W/meters"
for side in directA directB indirectA indirectB; do
  for pair in 'inference basic' 'inference rel' 'shared rel'; do
    read -r tag arm <<< "$pair"
    cd "$W/$tag-$side/v2"
    for seed in 10193 12409; do
      r=gates/results/$arm$seed
      extra=()
      other=relations
      if [[ $arm == rel ]]; then extra=(--relations); other=no-relations; fi
      python3 -I gates/x5.py --out "$r" --seed "$seed" --staged --packed --split \
        --admission witness-first --acquisition roots "${extra[@]}"
      python3 -I gates/x5-score.py "$r" --checkpoint pass1 --jobs 1 --skip-ablations \
        --arms cold library full "$other"
      python3 -I gates/x5-score.py "$r" --checkpoint state --jobs 1 \
        --arms full "$other" library no-policy no-guards no-theory no-words
      if [[ $arm == rel && $tag == inference ]]; then
        m="$W/meters/$side-$seed"
        identity=$(sha256sum "$r/manifest.json")
        sbcl --dynamic-space-size 12000 --script "$D/inference-meter.lisp" "$seed" \
          "${identity%% *}" "$m.sexp" > "$m.txt" 2> "$m.err"
      fi
      if [[ $side == directA ]]; then
        omit=(--skip-ablations)
        if [[ $tag == shared ]]; then omit=(); fi
        python3 -I gates/x5-score.py "$r" --checkpoint pass1 --out "$r/first" --jobs 1 \
          --arms no-policy no-guards no-theory no-words "${omit[@]}"
      fi
    done
  done
done
cd "$R"
F=$W/inference-directA/v2
J=$W/shared-directA/v2
python3 -I "$D/stage-access.py" "$W/inference" "$W/stageAccess/v2" "$W/facing" --jobs 3
python3 -I "$D/stage-access.py" "$W/inference" "$W/stageAccess/v2" "$W/facing" --confirm "$J" --jobs 1
python3 -I "$D/releases.py" "$F" "$J" "$W/releases"
```

Now repeat the three reporting commands. On the `releases.py` report add `--pack "$W/releases.tar.xz"` to read each new `first` directory from its run and retain the measurements. Packing excludes the altered states. The `stage-access.py` report also accepts `--pack` and `inference.py` accepts `--pack` with a directory. Times, residency and allocation may differ after rerunning. The diagnostic copies have an invalid training identity by construction. Only the scorer reads them. Each copy is checked against the endpoint from the corresponding frozen release where the two should coincide.

The independent interruption checks exercise both the catalog boundary and the stream. The finite curriculum can drain before the cap. The logs use the actual journal length.

```bash
for stop in 337 219 164; do
  flags=()
  if [[ $stop != 337 ]]; then flags=(--staged); fi
  python3 -I "$D/test_restart.py" --tree "$W/inference-indirectA" "$W/stop-$stop" \
    --stop "$stop" --steps 625 --packed --split --admission witness-first \
    --acquisition roots --relations "${flags[@]}"
done
```

### Separating advice from the size of a search step

Use the restored shared learner `$J` and its `rel10193` run from the previous section. Reconstruct the current scheduler with the same data from the catalog run. Reuse `$W/priority-directA` when restoring the rest below. The two tiny reproductions need only the sources.

```bash
cd "$R"
I=$D/results/inference
J=$W/shared-directA/v2
python3 -I "$D/versions.py" restore priority-directA "$W/priority-directA" --replica "$W/confirm-data/directA"
T=$W/priority-directA/v2
(cd "$J" && sbcl --script "$D/advice.lisp") | cmp - "$D/results/contracts/advice-before.txt"
(cd "$T" && sbcl --script "$D/advice.lisp") | cmp - "$D/results/contracts/advice-after.txt"
mkdir "$W/cut" "$W/model"
tar -xJf "$I/price.tar.xz" -C "$W/cut"
xzcat "$I/schedule-raw.tsv.xz" > "$W/schedule.tsv"
xzcat "$I/price-fixed.tsv.xz" > "$W/price-fixed.tsv"
python3 -I "$D/model-price.py" "$J" "$W/cut" "$W/model/price.tsv" \
  --schedule "$W/schedule.tsv" "$W/price-fixed.tsv"
for f in "$W/model/"*.tsv; do cmp "$f" "$I/$(basename "$f")"; done
```

To repeat the experiment from primitives, run the following in a separate destination. The control script changes the scheduling boundary in a private process. The repaired run uses the same paid archive, with the new code and no changes to the scheduler at runtime. The 1M screen in the original reproduces each measured trial exactly. The checker verifies the deterministic journal prefix, the no-advice controls and all cases at both allowances. Compare every column except `us` to the receipts when rerunning.

```bash
cd "$J"
r=$W/cut-fresh
python3 -I gates/x5.py --out "$r" --seed 10193 --staged --packed --split \
  --admission witness-first --acquisition roots --relations --steps 139
identity=$(sha256sum "$r/manifest.json")
sbcl --dynamic-space-size 8000 --script "$D/price-policy.lisp" "$r/" "${identity%% *}" > "$r/prices.tsv"
sbcl --dynamic-space-size 8000 --script "$D/price-policy.lisp" "$r/" "${identity%% *}" controls > "$W/controls.tsv"
cd "$T"
sbcl --dynamic-space-size 8000 --script "$D/price-policy.lisp" "$r/" "${identity%% *}" repaired > "$W/fixed.tsv"
mkdir "$W/model-fresh"
python3 -I "$D/model-price.py" "$J" "$r" "$W/model-fresh/price.tsv" \
  --schedule "$W/controls.tsv" "$W/fixed.tsv"
for f in "$W/model-fresh/"*.tsv; do
  diff -u <(cut -f1-15 "$I/$(basename "$f")") <(cut -f1-15 "$f")
done
```

### Priority at service time and during training

Start with the four `shared` trees from above, `$W/releases` and the restored `priority-directA`. Use these commands to verify the paired replays and all retrained models. The diagnostic archive includes the fixed models' additional scores and the two sets of first-release omissions of the retrained model.

```bash
cd "$R"
P=$D/results/priority
for side in directB indirectA indirectB; do
  python3 -I "$D/versions.py" restore "priority-$side" "$W/priority-$side" --replica "$W/confirm-data/$side"
done
for side in directA directB indirectA indirectB; do
  for seed in 10193 12409; do
    r=$W/priority-$side/v2/gates/results/rel$seed
    mkdir "$r"
    tar -xJf "$P/archives/$side-$seed.tar.xz" -C "$r"
  done
done
mkdir "$W/fixed"
tar -xJf "$P/archives/fixed.tar.xz" -C "$W/fixed"
python3 -I "$D/priority.py" "$W/shared" "$W/priority" "$W/fixed" \
  --releases "$W/releases" --out "$W/check-priority"
for f in "$W/check-priority/"*.tsv; do cmp "$f" "$P/$(basename "$f")"; done
python3 -I "$D/priority-summary.py" "$W/check-priority" | cmp - "$P/total.tsv"
```

To measure again, restore the `priority` trees without importing any results. Keep the `shared` results. The replay uses the same budget as the original held-out scoring. A disposable copy of the checkpoint supplies the unreachable policy. The scorer never writes to the learner.

```bash
for side in directA directB indirectA indirectB; do
  cd "$W/priority-$side/v2"
  for seed in 10193 12409; do
    r=gates/results/rel$seed
    python3 -I gates/x5.py --out "$r" --seed "$seed" --staged --packed --split \
      --admission witness-first --acquisition roots --relations
    python3 -I gates/x5-score.py "$r" --checkpoint pass1 --jobs 1 --skip-ablations \
      --arms cold library full no-relations
    python3 -I gates/x5-score.py "$r" --checkpoint state --jobs 1 \
      --arms full no-relations library no-policy no-guards no-theory no-words
    if [[ $side == directA ]]; then
      python3 -I gates/x5-score.py "$r" --checkpoint pass1 --out "$r/first" --jobs 1 \
        --arms no-policy no-guards no-theory no-words
    fi
  done
done
cd "$R"
python3 -I "$D/priority.py" "$W/shared" "$W/priority" "$W/fixed-again" --jobs 2
python3 -I "$D/priority.py" "$W/shared" "$W/priority" "$W/fixed-again" \
  --releases "$W/releases" --out "$W/priority-again"
```

### Repeated measurements for guard learning

Use `T=$W/priority-directA/v2` with both saved runs from the preceding section. The original releases belong to that tree. For both price stores, the three modes of the probe are uncached, cached and cached with a mid-panel reload.

```bash
cd "$R"
for pair in 'guardPrices guard-prices' 'guardSparse guard-sparse'; do
  read -r name folder <<< "$pair"
  python3 -I "$D/versions.py" restore "$name" "$W/$name" --replica "$W/confirm-data/directA"
  Y=$W/$name/v2
  G=$D/results/$folder
  for seed in 10193 12409; do
    r=$Y/gates/results/rel$seed
    mkdir "$r"
    tar -xJf "$G/archives/rel$seed.tar.xz" -C "$r"
  done
  mkdir "$W/panels-$name"
  tar -xJf "$G/archives/panels.tar.xz" -C "$W/panels-$name"
  python3 -I "$D/guard-prices.py" "$T" "$Y" "$W/panels-$name" --out "$W/check-$name"
  for f in "$W/check-$name/"*.tsv; do cmp "$f" "$G/$(basename "$f")"; done
done
(cd "$W/guardSparse/v2" && sbcl --script "$D/warm-trials.lisp") | cmp - "$D/results/contracts/positions-before.txt"
(cd "$R/v2" && sbcl --script "$D/warm-trials.lisp") | cmp - "$D/results/contracts/positions-after.txt"
```

To rerun each measurement, replace the two training extractions with the same `gates/x5.py` command for `directA` in the preceding section, from `$Y`. Instead of creating and unpacking the panel directory, let the driver create it.

```bash
python3 -I "$D/guard-prices.py" "$T" "$Y" "$W/panels-$name" --jobs 2
```

Then use the same reporting command. Program and price digests, cell counts, number of decisions and state comparisons are deterministic. CPU is measured. The checkpoint increment is in bytes for a readable serialization of the complete learner with and without the intermediate prices.


### Prices under rotation of the module panel

Use the following from the repository root with the confirmed direct A stream. The first learner always remeasures. The other two retain one complete deployed price per task. The last can also reuse a price from each stage, conditional on its budget.

```bash
cd "$R"
for tag in baselineFresh rotate1 rotate2; do
  python3 -I "$D/versions.py" restore "$tag" "$W/$tag" --replica "$W/confirm-data/directA"
done
for pair in 'rotate1 rotations' 'rotate2 rotated-columns'; do
  read -r tag result <<< "$pair"
  G=$D/results/$result
  for run in basic10193 basic12409 rel10193 rel12409 restart12409; do
    if [[ $run != restart* && $tag == rotate1 ]]; then
      b=$W/baselineFresh/v2/gates/results/$run
      mkdir "$b"
      tar -xJf "$G/archives/fresh-$run.tar.xz" -C "$b"
    fi
    t=$W/$tag/v2/gates/results/$run
    mkdir "$t"
    tar -xJf "$G/archives/rotate-$run.tar.xz" -C "$t"
  done
  python3 -I "$D/rotations.py" "$W/baselineFresh/v2" "$W/$tag/v2" "$W/check-$tag"
  for f in "$W/check-$tag/"*.tsv; do cmp "$f" "$G/$(basename "$f")"; done
done
```

For fresh training use the same source restores without importing results. Finish each of the jobs before reporting. Repeat the `rotations.py` invocations above. The reported CPU measurements will differ.

```bash
for tag in baselineFresh rotate1 rotate2; do
  cd "$W/$tag/v2"
  opts=(--staged --packed --split --admission witness-first --acquisition roots)
  for seed in 10193 12409; do
    python3 -I gates/x5.py --out "gates/results/basic$seed" --seed "$seed" "${opts[@]}"
    python3 -I gates/x5.py --out "gates/results/rel$seed" --seed "$seed" "${opts[@]}" --relations
  done
  if [[ $tag != baselineFresh ]]; then
    r=gates/results/restart12409
    python3 -I gates/x5.py --out "$r" --seed 12409 "${opts[@]}" --steps 141
    python3 -I gates/x5.py --out "$r" --seed 12409 "${opts[@]}" --resume
  fi
done
cd "$R"
```


## Reusing a first stage while changing theory

Use the direct A confirmation inputs from the earlier steps. The three source versions compare charging again, retaining the first stage, and checking the later proof repairs. To reconstruct the measurements from receipts, run the following in Bash.

```bash
cd "$R"
P=$D/results/model-prefix
for pair in 'unsharedModel fresh' 'sharedModel reuse' 'afterEvidence tested'; do
  read -r tag prefix <<< "$pair"
  python3 -I "$D/versions.py" restore "$tag" "$W/$tag" --replica "$W/confirm-data/directA"
  for file in "$P/archives/$prefix-"*.tar.xz; do
    name=$(basename "$file" .tar.xz)
    run=$W/$tag/v2/gates/results/${name#*-}
    mkdir "$run"
    tar -xJf "$file" -C "$run"
  done
done
python3 -I "$D/model-prefix.py" "$W/unsharedModel/v2" "$W/sharedModel/v2" "$W/check-prefix"
python3 -I "$D/model-proof.py" "$W/sharedModel/v2" "$W/afterEvidence/v2" "$W/check-prefix/evidence.tsv"
for f in training jobs evidence; do cmp "$W/check-prefix/$f.tsv" "$P/$f.tsv"; done
```

For new measurements use the same restore commands in a fresh directory without extracting the receipts. Train as follows. Run the two comparison programs above using a new output directory. Expect CPU time and the source identifiers to be machine dependent.

```bash
opts=(--staged --packed --split --admission witness-first --acquisition roots)
for tag in unsharedModel sharedModel afterEvidence; do
  cd "$W/$tag/v2"
  for seed in 10193 12409; do
    python3 -I gates/x5.py --out "gates/results/basic$seed" --seed "$seed" "${opts[@]}"
    python3 -I gates/x5.py --out "gates/results/rel$seed" --seed "$seed" "${opts[@]}" --relations
  done
  python3 -I gates/x5.py --out gates/results/confirm10193 --seed 10193 "${opts[@]}" --relations --confirm-model
done
cd "$W/sharedModel/v2"
run=gates/results/restart12409
python3 -I gates/x5.py --out "$run" --seed 12409 "${opts[@]}" --steps 169
cp "$run/state.sexp" "$run/partial.sexp"
python3 -I gates/x5.py --out "$run" --seed 12409 "${opts[@]}" --resume
cd "$R"
```

## The final crossed study

Start with `R`, `W`, `D`, `replica-data` and `school-data` as above. Use the `contexts-data` from [Recurring pairs](#recurring-pairs) and the disjoint `confirm-data` generated with seed 2026121381. Only the input generation steps of those studies are needed here.

```bash
cd "$R"
prior=("$W/replica-data" "$W/school-data"
       "$W/contexts-data/"{directA,directB,indirectA,indirectB}
       "$W/confirm-data/"{directA,directB,indirectA,indirectB})
args=()
for base in "${prior[@]}"; do args+=(--exclude "$base"); done
python3 -I v2/gates/make-x5-tasks.py "$W/cross-data" --independent-of v2/gates/results/tasks \
  --seed 20261215 "${args[@]}"
python3 -I "$D/new-frames.py" "$W/cross-data" v2/gates/results/tasks "${prior[@]}" \
  | cmp - "$D/results/new-frames.txt"
python3 -I "$D/versions.py" restore cross "$W/cross-pilot" --replica "$W/cross-data"
python3 -I "$D/versions.py" restore crossRoot "$W/cross" --replica "$W/cross-data"
```

### Check the interrupted pilot

The first tree has the refused fold. The second is the version used for the entire replacement study. Verify the stored states against their event prefixes and recover the last committed expense of the pilot. The pilot archive contains no usable scores. A new run of the diagnostic uses six to 32 synthetic rows.

```bash
C=$D/results/contracts
tar -xJf "$C/pilot.tar.xz" -C "$W/cross-pilot/v2/gates/results"
python3 -I "$D/pilot.py" "$W/cross-pilot/v2" "$W/pilot.tsv"
cmp "$W/pilot.tsv" "$C/pilot.tsv"
for pair in cross-pilot:before cross:after; do
  (cd "$W/${pair%:*}/v2" && sbcl --script "$D/stride.lisp") \
    | cmp - "$C/stride-${pair#*:}.txt"
done
```

### Verify the receipts

Use one fresh restored tree per study. The two commands are independent. For `replica`, use `versions.py restore replica "$W/replica" --replica "$W/replica-data"` once before running this. The directories under `v2/gates/results` must be free of any earlier training or extracted checkpoints.

```bash
cd "$R"
for study in replica cross; do
  python3 -I "$D/hourly.py" "$study" "$W/$study" "$W/verified-$study" \
    --jobs 2 --read "$D/results/$study"
done
```

This checks the compressed measurements and every derived table against the study manifest, extracts the raw files and rebuilds the tables in a new directory. It checks that the regenerated tables agree byte for byte. The timings come from those files. It does not run another ten hours of training or re-solve the tasks. For `replica` the separate memory replays have their own checks above.

For `cross` the [pairing code](cross-report.py) checks that all observations of a learner use prefixes of the same job table, including the job just before each publication and the first job above or at the threshold. It verifies the receipts for every scored arm, including name omissions. The two first-encounter rows per checkpoint include and exclude the colliding training pair. The transfer comparisons use all 240 expressions with both input regimes kept together for resampling. `training-off` and `training-on` compare two training histories at a common setting of the relation solver. `toggle` changes only that setting on a fixed model. `relations` and `transport` change the indicated option in both phases. A blank payback count is not a zero.

### Follow a definition into service

After `hourly.py --read` use the restored raw files and the regenerated reports. The following checks use the two smaller manifests under the study. The growth rows of `effects.tsv` compare the two releases of a single arm. Endpoint rows add the omitted component back to that release. Price includes verification.

```bash
python3 -I "$D/hourly-overview.py" "$W/verified-cross" "$W/cross-overview"
python3 -I "$D/release-path.py" "$W/cross" "$W/verified-cross" "$W/cross-path"
for t in overview path; do
  (cd "$W/cross-$t" && sha256sum --quiet -c "$D/results/cross/$t/SHA256SUMS")
done
```

For [the late nomination counts](x5-releases.md#where-did-the-extra-definitions-go), filter `path/names.tsv` to `period=late` and `kind=all` and sum the columns over runs. This tracks unique discoveries by **birth**. The period in `path/votes.tsv` instead uses the job at which a vote took place. It includes work on pending proposals and repeated votes, even if work remains at publication. `campaigns.tsv` uses completed campaigns and the closing job. A group can include older definitions needed by a broadened view. An older dependency may be inactive in both dictionaries. `incumbent_only` is the stricter count of votes confined to names already deployed.

### Rerun training and scoring

Use another clean restore. The eight training processes ran concurrently in the experiment. This example shows the same commands serially. To reproduce a particular decision boundary, replace `--train` by `--steps N` from a published job table and score `state` directly. A time boundary on a different machine can contain different decisions. With `--train` the two additional work releases cost no learning steps. A job can overshoot a threshold, and a run can end before the second threshold. For the main runner, `--cells N` requests a cumulative stopping limit and `--at-cells N ...` requests additional publications. In `replica.py`, `--cells N` selects a published state for **scoring**.

```bash
cd "$W/cross/v2"
for a in p t r u; do
  for seed in 14503 17891; do
    python3 -I "$D/replica.py" --cross "$a" "$seed" --train --heap 36000
    for hour in {1..10}; do
      python3 -I "$D/replica.py" --cross "$a" "$seed" --hour "$hour" --jobs 2
    done
    for mark in 30000000000 240000000000; do
      if [[ -s gates/results/$a$seed/c$mark.sexp ]]; then
        python3 -I "$D/replica.py" --cross "$a" "$seed" --cells "$mark" --jobs 2
      fi
    done
  done
done
python3 -I "$D/hourly.py" cross "$W/cross" "$W/fresh-cross" --jobs 2 --pack
```

For an interrupted training process, capture the recovery evidence before resuming as for `replica`. Pass the directory of recovery archives with `--evidence` to `hourly.py`. For a separate test of crossing several boundaries in one job and resuming at a work limit see [work-boundaries.py](work-boundaries.py) and [its receipt](results/checks/work-boundaries.txt).


### Check changes to permissions in an existing kernel

Use the same `cross-data` as above. Restore `cross` once if you skipped the other experiments. No learner is needed.

```bash
cd "$R"
python3 -I "$D/versions.py" restore beforeReplay "$W/beforeReplay" --replica "$W/cross-data"
for item in beforeReplay:before cross:after; do
  (cd "$W/${item%:*}/v2" && sbcl --script "$D/replay-permissions.lisp") \
    | cmp - "$D/results/contracts/permissions-${item#*:}.txt"
done
python3 -I "$D/work-boundaries.py" "$W/cross/v2" "$W/boundaries" | cmp - "$D/results/checks/work-boundaries.txt"
python3 -I "$D/work-boundaries.py" v2 "$W/boundaries-current" | cmp - "$D/results/checks/work-boundaries-current.txt"
```


## Evidence on edited equations and inverse solvers

Use the interrupted pilot tree for the earlier behavior. The programs below import only the kernel. The current code also checks these cases in `tests/algebra.lisp`.

```bash
cd "$R"
for item in "law-types typing" "solver-proof solver"; do
  read -r script name <<< "$item"
  (cd "$W/cross-pilot/v2" && sbcl --script "$D/$script.lisp") > "$W/$name-before.txt"
  (cd v2 && sbcl --script "$D/$script.lisp") > "$W/$name-after.txt"
  for side in before after; do
    cmp "$W/$name-$side.txt" "$D/results/contracts/$name-$side.txt"
  done
done
```


## The vote on the changed definition

Use the two direct A trees and archives from [training with the relation solver](#training-and-using-the-relation-solver). Score from the admission journals and the learner's validation block only. Each run reconstructs both scopes. The two historical comparisons require exact agreement with the archived vectors of verdicts and work. None of the diagnostic tables is input to training.

```bash
cd "$R"
V=$D/results/inference/vote
mkdir "$W/votes"
for engine in earlier shared off; do
  tree=$W/shared-directA/v2
  if [[ $engine == earlier ]]; then tree=$W/inference-directA/v2; fi
  for body in earlier shared; do
    name=$engine-$body.tsv
    (cd "$tree" && sbcl --noinform --dynamic-space-size 6000 --script "$D/vote.lisp" \
      "$W/inference-directA/v2/gates/results/rel12409/" "$W/shared-directA/v2/gates/results/rel12409/" \
      "$engine" "$body") > "$W/votes/$name"
    xz -dc "$V/$name.xz" | cmp - "$W/votes/$name"
  done
done
python3 -I "$D/vote.py" "$W/votes" "$W/checked-votes"
for f in votes changes; do cmp "$W/checked-votes/$f.tsv" "$V/$f.tsv"; done
```


## Choosing the next attempt

The [retrospective analysis](forecast.py) is part of `hourly.py`. After restoring the independent `replica` and `cross` ten-hour runs, look under `returns/forecast` in each output tree. Each prediction is made from other problems' earlier completed blocks in the same learner and visit number. The target problem contributes only features of its preceding failure. The learner's admission verdict trains the predictor. Wide rows are used only to score the order.

### Rebuild the live experiment inputs

Use the directories from [the crossed study](#the-final-crossed-study), including the `prior` array and `cross-data`. This is a new population. Restore the rank version once, then choose either the archived results or fresh training. The membership and order of the archive do not affect the task generator.

```bash
cd "$R"
Z=$D/results/forecast
avoid=("${prior[@]}" "$W/cross-data")
options=()
for p in "${avoid[@]}"; do options+=(--exclude "$p"); done
python3 -I v2/gates/make-x5-tasks.py "$W/rank-data" --independent-of v2/gates/results/tasks \
  --seed 20261216 "${options[@]}"
python3 -I "$D/new-frames.py" "$W/rank-data" v2/gates/results/tasks "${avoid[@]}" | cmp - "$Z/frames.txt"
python3 -I "$D/versions.py" restore rank "$W/rank" --replica "$W/rank-data"
K=$W/rank/v2
for name in one two; do
  mkdir "$K/gates/results/$name"
  tar -xJf "$Z/$name.tar.xz" -C "$K/gates/results/$name"
done
python3 -I "$D/rank-resume.py" "$K"
```

### Reusing an answer on a projected column

After restoring `rank` above, compare the same projected problem and the same test source on both kernels. This test has no dependency on the training run.

```bash
(cd "$W/rank/v2" && sbcl --script "$D/leaf-price.lisp") | cmp - "$D/results/contracts/leaf-before.txt"
(cd "$R/v2" && sbcl --script "$D/leaf-price.lisp") | cmp - "$D/results/contracts/leaf-after.txt"
```

### Check the archived decisions

The [report](rank-report.py) checks the manifest, work boundaries, journals and scoring receipts, then reconstructs every retry order. [The independent replay](retry-order.py) reimplements the predictor in Python and obtains just the pseudorandom permutations from a [small SBCL script](draws.lisp). It sees no task names or judging examples in fitting the probabilities. The task numbers group successive visits. The script rejects an attempt to extrapolate past the first visit to the largest allowance, where eligibility would need another check.

```bash
A=$Z/live
(cd "$A" && sha256sum -c --quiet SHA256SUMS)
for mode in plain ranked both both-ranked; do
  for seed in 20477 26317; do
    run=$K/gates/results/$mode-$seed
    mkdir "$run"
    tar -xJf "$A/$mode-$seed.tar.xz" -C "$run"
  done
done
python3 -I "$D/rank-report.py" "$K" "$W/check-ranked" --evidence "$A"
for f in "$A"/*.tsv; do cmp "$f" "$W/check-ranked/$(basename "$f")"; done
```

### Train again from primitives

Use separate directories from the extraction commands above. The first group verifies continuation at 370 jobs. In the main study the launcher's `--cells` value is a cumulative limit. Each score uses the first complete job to cross the stated total. A score can run as soon as the corresponding checkpoint has been published. The independent processes can also run sequentially.

```bash
cd "$K"
opts=(--seed 20477 --heap 18000 --packed --split --admission witness-first --acquisition roots --rank-retries)
python3 -I gates/x5.py "${opts[@]}" --out gates/results/one --steps 490
python3 -I gates/x5.py "${opts[@]}" --out gates/results/two --steps 370
cp gates/results/two/state.sexp gates/results/two/partial.sexp
python3 -I gates/x5.py "${opts[@]}" --out gates/results/two --steps 490 --resume
python3 -I "$D/rank-resume.py" "$K"
for mode in plain ranked both both-ranked; do
  for seed in 20477 26317; do
    python3 -I "$D/ranking.py" "$mode" "$seed" --train
    python3 -I "$D/ranking.py" "$mode" "$seed" --score 15000000000 30000000000 60000000000 90000000000
  done
done
python3 -I "$D/rank-report.py" "$K" "$W/new-rank" --pack
cd "$R"
```


## Failure inside a requirement

Restore the [leaf freeze](versions/leaf/SHA256SUMS) after generating the gate inputs as for the other `--other-gates` studies. Measure calls to the ordinary requirement test. The observer counts all trials, including those which end in a ledger interruption. The included problems are listed by name in the [original receipts](results/requirements/visits).

```bash
python3 -I "$D/versions.py" restore leaf "$W/leaf"
mkdir -p "$W/requirements"
(
  cd "$W/leaf/v2"
  for suite in public/lf250 public/eclist public/1darc x7-lifted; do
    for scope in cold lib; do
      file=${suite##*/}-$scope.tsv
      sbcl --noinform --dynamic-space-size 9000 --script "$D/failure-scale.lisp" "$suite" "$scope" \
        > "$W/requirements/$file"
      cmp "$W/requirements/$file" "$D/results/requirements/visits/$file"
    done
  done
)
python3 -I "$D/failure-scale.py" "$W/requirements" | cmp - "$D/results/requirements/cost.tsv"
```

### A finite grammar under an open requirement

The [first implementation](versions/demand0/SHA256SUMS) adds `v2/demand.lisp` and a flag for keeping faults during a split. The flag matters when the caller uses `try`. It leaves the earlier witness code on the old path. These scripts run with a new empty kernel. The explicit reference expands ordered syntax trees. Every test checks agreement on success, cost or failure and reruns any answer after filling in the expression.

```bash
python3 -I "$D/versions.py" restore demand0 "$W/demand"
(
  cd "$W/demand/v2"
  sbcl --noinform --dynamic-space-size 11000 --script "$D/demand-check.lisp" seven > "$W/exhaustive.tsv"
  sbcl --noinform --dynamic-space-size 11000 --script "$D/demand-gap.lisp" > "$W/panel.txt"
)
cmp "$W/exhaustive.tsv" "$D/results/requirements/exhaustive.tsv"
cmp "$W/panel.txt" "$D/results/requirements/panel.txt"
```

The larger [context comparison](demand-corpus.lisp) uses the same expressions, an independent set of inputs and a held judgment. It should give the same [per-task results](results/requirements/sample.tsv). The columns `reference-score` and `score` count matches out of 32. Work for the explicit comparison excludes grammar generation. Each task occurs twice.

```bash
T=$D/results/requirements
O=$W/combined
(cd "$W/demand/v2" && sbcl --noinform --dynamic-space-size 11000 \
  --script "$D/demand-corpus.lisp") > "$W/sample.tsv"
cmp "$W/sample.tsv" "$T/sample.tsv"
python3 -I "$D/demand-summary.py" "$W" "$O"
cmp "$O/reference.tsv" "$T/reference.tsv"
cmp "$O/paired.tsv" "$T/paired.tsv"
```
### Trying the new answer inside the ordinary solver

Restore [demand1](versions/demand1/SHA256SUMS) for a competitor among the leaves of the search tree. Its `:feedback` switch limits it to contexts that can call the missing term on inputs outside its bank. The option `all` produces `t` in the saved table. [Run the same comparison](demand-service.lisp) for the two dictionaries. The [summary](demand-service.py) checks the former control receipts as well as checking work and matching the decisions. The [small constructed case](demand-calls.lisp) also compares grammar sizes and costs at 160 bounds.

```bash
T=$D/results/requirements
O=$W/service1
python3 -I "$D/versions.py" restore demand1 "$W/demand1"
mkdir -p "$O/visits"
(
  cd "$W/demand1/v2"
  sbcl --noinform --dynamic-space-size 11000 --script "$D/demand-calls.lisp" > "$O/calls.txt"
  for suite in public/lf250 public/eclist public/1darc x7-lifted; do
    for scope in cold lib; do
      file=${suite##*/}-$scope.tsv
      sbcl --noinform --dynamic-space-size 13000 --script "$D/demand-service.lisp" \
        "$suite" "$scope" first 3000000 > "$O/visits/$file"
    done
  done
)
python3 -I "$D/demand-service.py" "$O/visits" "$O" --control "$T/visits" --budget 3000000
diff -qr "$O" "$T/service1"
```
For the scheduling controls use [demand2](versions/demand2/SHA256SUMS). Each discard condition also charges grammar counting. [Check](demand-shadow.py) that both decisions and charges replay exactly for every original arm, and that discarding a proposal changes nothing on tasks without one.

```bash
T=$D/results/requirements
O=$W/service2
python3 -I "$D/versions.py" restore demand2 "$W/demand2"
mkdir -p "$O/visits"
(
  cd "$W/demand2/v2"
  for suite in public/lf250 public/eclist public/1darc x7-lifted; do
    for scope in cold lib; do
      file=${suite##*/}-$scope.tsv
      sbcl --noinform --dynamic-space-size 13000 --script "$D/demand-service.lisp" \
        "$suite" "$scope" first 3000000 off feedback all shadow shadow-all priority only skip > "$O/visits/$file"
    done
  done
)
python3 -I "$D/demand-service.py" "$O/visits" "$O" --control "$T/visits" --budget 3000000 \
  --methods off feedback t shadow shadow-all priority only skip
python3 -I "$D/demand-shadow.py" "$O" --verify "$T/service1"
diff -qr "$O" "$T/service2"
```
### Same transition, different visibility

[Generate](make-recurrences.py) 128 transitions in an independent interpreter. The only use of the target expression in the [Lisp script](recurrences.lisp) is in a separate invocation with no solving, to confirm all 53,248 examples and compare body sizes. The normal run uses the given examples, a fresh kernel for each solve and two judging samples. `near` and `far` give matches out of 96. The [table generator](recurrences.py) checks for missing or duplicate tasks, status errors, overruns and changes under the discard control without a proposal.

```bash
O=$W/recurrences
T=$D/results/requirements/recurrences
mkdir -p "$O/trials"
python3 -I "$D/make-recurrences.py" "$O/list.sexp"
(cd "$O" && sha256sum list.sexp > SHA256SUMS)
cmp "$O/SHA256SUMS" "$T/SHA256SUMS"
(
  cd "$W/demand2/v2"
  sbcl --noinform --dynamic-space-size 11000 --script "$D/recurrences.lisp" \
    "$O/list.sexp" 0 1 0 | cmp - "$T/truth.txt"
  for i in 0 1; do
    sbcl --noinform --dynamic-space-size 13000 --script "$D/recurrences.lisp" \
      "$O/list.sexp" "$i" 2 5000000 > "$O/trials/$i.tsv"
  done
)
python3 -I "$D/recurrences.py" "$O"
diff -qr "$O/trials" "$T/trials"
for f in decisions.tsv contrasts.tsv; do cmp "$O/$f" "$T/$f"; done
```
### Checking the integrated trace search

The [demand3](versions/demand3/SHA256SUMS) freeze records the integrated search. The harness prints `feedback` for an enabled switch. A direct grammar run has an additional scope charge since `demand0`. Compare every field except that payment to the older exhaustive run. The development controls must agree with the first profile. The [same rule generator](make-recurrences.py) supplies the matched transitions above.

```bash
T=$D/results/requirements
O=$W/service3
python3 -I "$D/versions.py" restore demand3 "$W/demand3"
mkdir -p "$O/integrated/trials" "$O/first/visits" "$O/rest/visits"
(
  cd "$W/demand3/v2"
  sbcl --noinform --dynamic-space-size 11000 --script "$D/demand-check.lisp" seven > "$O/exhaustive.tsv"
  sbcl --noinform --dynamic-space-size 11000 --script "$D/demand-calls.lisp" > "$O/calls.txt"
  sbcl --noinform --dynamic-space-size 13000 --script "$D/recurrences.lisp" \
    "$W/recurrences/list.sexp" 0 1 5000000 off feedback > "$O/integrated/trials/0.tsv"
  for slice in first rest; do
    for suite in public/lf250 public/eclist public/1darc x7-lifted; do
      for scope in cold lib; do
        file=${suite##*/}-$scope.tsv
        sbcl --noinform --dynamic-space-size 13000 --script "$D/demand-service.lisp" \
          "$suite" "$scope" "$slice" 3000000 off feedback > "$O/$slice/visits/$file"
      done
    done
  done
)
cmp <(cut -f1-11 "$O/exhaustive.tsv") <(cut -f1-11 "$T/exhaustive.tsv")
python3 -I "$D/recurrences.py" "$O/integrated" --arms off feedback --pairs
python3 -I "$D/demand-service.py" "$O/first/visits" "$O/first" --methods off feedback \
  --control "$T/visits" --budget 3000000
python3 -I "$D/demand-service.py" "$O/rest/visits" "$O/rest" --methods off feedback --budget 3000000
diff -qr "$O" "$T/service3"
```
Run the separate [control](versions/demand4/SHA256SUMS) for attributing the changes in the larger slice. The new option suppresses installation once the same search and grammar count have been paid. All earlier receipts are required to agree with independent executions.

```bash
T=$D/results/requirements
O=$W/service4
python3 -I "$D/versions.py" restore demand4 "$W/demand4"
mkdir -p "$O/visits"
(
  cd "$W/demand4/v2"
  for suite in public/lf250 public/eclist public/1darc x7-lifted; do
    for scope in cold lib; do
      file=${suite##*/}-$scope.tsv
      sbcl --noinform --dynamic-space-size 13000 --script "$D/demand-service.lisp" \
        "$suite" "$scope" rest 3000000 off feedback shadow > "$O/visits/$file"
    done
  done
)
python3 -I "$D/demand-service.py" "$O/visits" "$O" --methods off feedback shadow --budget 3000000
python3 -I "$D/demand-shadow.py" "$O" --verify "$T/service3/rest" --contrasts shadow/feedback --sections
diff -qr "$O" "$T/service4"
```
### New checks on the eight gains

[Rechallenge the gained answers](refute-folds.lisp) and the rest of the counting family on longer inputs. The Lisp scorer verifies that all twelve reference functions match every original observation before calling the solver. It excludes those inputs, including the official judging rows, from the auxiliary oracle and extended tests. It supplies only examples to the solver. The returned status matters. In particular a returned candidate with status `refuted` is not accepted.

```bash
(cd "$W/demand3/v2" && sbcl --noinform --dynamic-space-size 11000 --script "$D/refute-folds.lisp") \
  | cmp - "$D/results/requirements/challenge.tsv"
```
### Reproduce conditional search and one-at-a-time removals

The [runner](guards.py) restores `conditionalCost` and `isolatedGuards` on the original public data. It calls the independent [generator](make-guards.py), checks every example with the VM, enumerates all small typed grammars with and without lazy branches, and runs [five fuel probes](branch-fuel.lisp). It rebuilds the transition, challenge and public comparisons. It requires both earlier controls and the common treatments to agree on every recorded field. Reuse a freshly extracted public data tree at the paths required by `versions.py`. All working directories in this example start empty.

```bash
O=$W/check-guards
T=$D/results/requirements
python3 -I "$D/guards.py" "$O" --jobs 3
diff -qr "$T/conditional" "$O/conditional"
(cd "$O/conditionalCost/v2" && sbcl --script "$D/refute-folds.lisp" --branches) \
  | cmp - "$T/branches.tsv"
python3 -I "$D/versions.py" restore branches "$W/branches"
python3 -I "$D/released-branches.py" "$W/branches" "$W/check-branches" --jobs 3
```

To recompute just the tables use `python3 -I "$D/guards.py" "$O" --tables` with a writable copy of `conditional` under `$O`. In the comparison sources, `feedback` uses eager splits and strict operators, `strict` also skips computations following a fault, and `eager` and `guarded` add the two control forms. `no-if` removes conditional choice, `no-try` removes fault recovery. The [integration check](released-branches.py) runs the actual retained searches from [branches](versions/branches/SHA256SUMS) on the two transition sets and the guarded search on all 2,974 public decisions. Also compare the five rechallenged verdicts and their two budgets. The production switch accepts `t` for strict search and `:guarded` to include the two special forms. The experiments with earlier configurations of the switch use their own manifests.
### Service effects of changing a grammar

The [overview](hourly-overview.py) is derived from the hourly comparison and the endpoint controls. [The two access changes](roles.lisp) can be tested on the same extracted runs. Use the tree from “Verify the receipts” after `hourly.py` has extracted the experiment. The [driver](roles.py) loads the scoring definitions from the archived source and calls the same service controls in separate processes. It verifies the unchanged endpoints against every deterministic trial field. CPU, wall time and allocations are omitted from this comparison. The one-time vocabulary price is printed separately. No checkpoint is rewritten.

```bash
T=$D/results/replica
python3 -I "$D/hourly-overview.py" "$W/verified-replica" "$W/replica-summary"
diff -qr "$T/overview" "$W/replica-summary"
python3 -I "$D/roles.py" "$W/roles" --tree "$W/replica" --jobs 3
diff -qr "$T/roles" "$W/roles"
```

The labels specify the test panel, hour of the archive and guidance, hour of the general grammar, hour of the composition grammar and choice of guidance. The transfer panel includes the shifted sample. `relative=first` compares with the original full answer at hour one. `relative=same` changes only which names are available within the same archive and guidance arm.

## Calls between archived programs

First [rebuild the live inputs](#rebuild-the-live-experiment-inputs) through the creation of `rank-data`. This replay extracts the checkpoint with its recorded SHA-256 from the earlier training archive, restores `calls0` and `groundShare`, tests fuel handling and checks all deterministic fields of all 9,792 trials against the saved records. CPU microseconds and bytes allocated can vary.

```bash
(cd "$D/results/sharing" && sha256sum --quiet -c SHA256SUMS)
python3 -I "$D/sharing.py" "$W/sharing" --data "$W/rank-data" --jobs 3
```

Read `totals.tsv` by scope. In `bare` no table is used. In `logical` the original fuel and work are both charged. In `paid` the cost of each hit replaces the actual work in the solver ledger while consuming the same fuel. The three digits enable reference keys, the work bound for suitable bodies and a restriction to nested calls, in that order. Zero digits select structural keys, conservative fuel and all calls. `net` subtracts the charge from the work saved on the visited proposals. Compare actual `work` between searches to include changes in effort at the cap.


## Simultaneous requirements

The [joint study](joint-study.py) restores both preliminary versions and checks the direct product enumeration, the single-expression regression and the three kinds of context with the same unknown functions. The second command group hides the context too and verifies the earlier controls. Use a new working directory on each run.

```bash
T=$D/results/requirements
python3 -I "$D/joint-study.py" "$W/joint" --jobs 4
diff -qr "$W/joint/experiments" "$T/joint"
python3 -I "$D/versions.py" restore jointIntegrated "$W/jointIntegrated"
python3 -I "$D/joint-service.py" "$W/anonymous/integrated" --tree "$W/jointIntegrated" --jobs 6
diff -qr "$W/anonymous/integrated" "$T/joint-service"
```

`original` retains the declined explicit calls. `calls` admits direct application to checked lambdas. `cells` changes just the link limit from 400,000 to five million. In the integrated solver use `pairs/fold` for the original tasks with the context hidden. `recurrences/last` and `extra/last` repeat the two earlier samples. `decisions.tsv` includes status and program changes. The ordinary solver's residual and ambiguous fits are excluded from checked and wrong counts.


## Origin, input selection and oracle feedback

Follow [the public input instructions](#reproduce-conditional-search-and-one-at-a-time-removals) through generation of the task files. Restore the selection prototype once. Give each study a separate working directory. The scripts create their own examples, including fresh reference programs and input splits, and validate their evaluations. The last comparison reads the recorded changes from the service run and executes the printed answers on additional inputs.

```bash
T=$D/results/requirements
python3 -I "$D/versions.py" restore selection "$W/selection"
python3 -I "$D/selection.py" "$W/origin-test/repeat" --tree "$W/selection" --jobs 4
diff -qr "$W/origin-test/repeat" "$T/selection"
python3 -I "$D/selection-feedback.py" "$W/origin-test/feedback" --tree "$W/selection" --jobs 3
diff -qr "$W/origin-test/feedback" "$T/selection-feedback"
python3 -I "$D/selection-gains.py" "$W/selection" "$W/origin-test/gains" --source "$W/origin-test/repeat"
cmp "$W/origin-test/gains/gains.tsv" "$T/selection-gains.tsv"
```

In these frozen versions `source` restricts the update to the two bound variables and constants. `source-full` retains variables of the caller. `source-control` and `source-ambient` respectively use the same observation to try the joint grammar with no origin restriction. The first two increase the search price even if the observation turns out to mislead. Read the `base` and `method` fields together. Feedback `status=consistent` requires a solved outcome and complete agreement with all 64 oracle rows. Independently require `near=far=96` for a checked solve. `violations` counts the number of acquired rows whose output does not occur anywhere in their input.

### Check origins and alternatives on a successful trace

Keep the same `T`, `W` and `D` as above. These are development experiments. The first two programs rerun the previous controls along with the new conditions. The `root` check evaluates the actual gains on additional, signed inputs. All comparisons read the same budget and verdict fields. The positive check constructs its own small grammars and independently enumerates assignments.

```bash
python3 -I "$D/versions.py" restore origin "$W/originTree"
python3 -I "$D/origin.py" "$W/root/test" --tree "$W/originTree" --jobs 5
diff -qr "$T/origin" "$W/root/test"
python3 -I "$D/direct.py" "$W/root/sample" --tree "$W/originTree" --jobs 3
diff -qr "$T/direct" "$W/root/sample"
python3 -I "$D/selection-gains.py" "$W/originTree" "$W/extra" --source "$T/origin" --methods root
cmp "$T/origin-gains.tsv" "$W/extra/gains.tsv"
python3 -I "$D/versions.py" restore rivals "$W/rivalsTree"
(cd "$W/rivalsTree/v2" && sbcl --script "$D/positive-check.lisp") > "$W/positive.tsv"
cmp "$T/positive.tsv" "$W/positive.tsv"
python3 -I "$D/rival-study.py" "$W/rivals/sample" --direct --tree "$W/rivalsTree" --jobs 3
diff -qr "$T/rival-direct" "$W/rivals/sample"
python3 -I "$D/rival-study.py" "$W/rivals/service" --tree "$W/rivalsTree" --jobs 5
diff -qr "$T/rivals" "$W/rivals/service"
python3 -I "$D/selection-feedback.py" "$W/rivals/fb" --tree "$W/rivalsTree" --direct --jobs 3
diff -qr "$T/direct-feedback" "$W/rivals/fb"
```

The `root` and `review` methods use the origin condition on the two parts of a fold. The `direct` and `rivals` methods add the separate route for selecting expressions outside folds. In each pair the latter method looks for alternative expressions on the successful trace. `extended` relaxes its time allowance. `independent` adds the separate route to the guarded control without the origin condition for the fold. In `direct-feedback` the budget drops to 1.25M per task and there are 32 conditions in each of five roles. A row with a fitting answer and `status=underdetermined` remains an abstention.
### Integrated modes

Restore `typedSearch`. The service comparison reads the earlier `rivals` controls. The `strict` label names the strict behavior of `t`. The other labels use the switch of the same name. Neither a binder's index nor an output position is a root argument. `d-selected` counts uses of the origin grammar, `d-hit` counts returns in subproblems, and `d-reviewed` counts attempts to find alternatives on successful traces.

```bash
cd "$R"
T="$D/results/requirements"
python3 -I "$D/versions.py" restore typedSearch "$W/typedSearch"
for x in positive selection joint; do
  (cd "$W/typedSearch/v2" && sbcl --script "$D/$x-check.lisp") > "$W/release-$x.tsv"
done
cmp "$T/positive.tsv" "$W/release-positive.tsv"
cmp "$T/selection/check.tsv" "$W/release-selection.tsv"
cmp "$T/typed-joint.tsv" "$W/release-joint.tsv"
diff <(cut -f1-9 "$T/joint/recheck.tsv") <(cut -f1-9 "$W/release-joint.tsv")
python3 -I "$D/typed-replay.py" "$W/typed/service" --tree "$W/typedSearch" --jobs 4
diff -qr "$T/typed" "$W/typed/service"
python3 -I "$D/typed-replay.py" "$W/typed/questions" --tree "$W/typedSearch" --jobs 3 --feedback
diff -qr "$T/typed-feedback" "$W/typed/questions"
```

The first nine columns of `typed-joint.tsv` compare the syntax counts, solution sets and check counts. The last two count work, including the newer type-expansion charges. The positive and origin checks should reproduce exactly. To regenerate the derived summary tables alone, copy the corresponding directory and run `typed-replay.py` without `--tree`. The program compares jobs by role, index and name.

### X5 with and without diagnostic counters

The source tree `observer` has the same solver with per-job and per-task measurements. The earlier build lacks those columns. Restore the original states and verify source identity, event boundaries, the two 490-job runs with and without resumption, and the paired diagnostics on validation. Run the following after the `typedSearch` restore above. Extract in fresh results folders.

```bash
cd "$R"
Z=$D/results/trace-preflight
python3 -I "$D/versions.py" restore observer "$W/observer"
for spec in typedSearch observer; do
  tar -xJf "$Z/$spec.tar.xz" -C "$W/$spec/v2/gates/results"
done
python3 -I "$D/trace-resume.py" "$W/typedSearch/v2" "$W/observer/v2"
```

To train the preflight again, use the same two fresh restores **without** extracting the archives. Add `--run` to the final command. It also attempts a mismatched restart and checks that every preexisting file remains unchanged. The two builds use prefixes of 4 and 16 validation cases. The common prefix must agree for all five service settings apart from resource measurements and the additional columns.

### Independent population for the trace experiment

Use `prior` from the crossed study and the generated `cross-data` and `rank-data` folders above. This step does not read a scoring table. `observations` is the measured release with those new inputs.

```bash
cd "$R"
omit=("${prior[@]}" "$W/cross-data" "$W/rank-data")
options=()
for p in "${omit[@]}"; do options+=(--exclude "$p"); done
python3 -I v2/gates/make-x5-tasks.py "$W/observations-data" --independent-of v2/gates/results/tasks \
  --seed 20261225 "${options[@]}"
python3 -I "$D/new-frames.py" "$W/observations-data" v2/gates/results/tasks "${omit[@]}" \
  | cmp - "$D/results/trace-preflight/frames.txt"
python3 -I "$D/versions.py" restore observations "$W/observations" --replica "$W/observations-data"
```
### Shared questions and backjumping

`backjump` is an isolated experiment built from `observer`. The negative control copies it again in a temporary directory and removes just the test of the cheapest price. The results for other controls must continue to find an answer and at least one disabled check must now miss. These commands reproduce the refutation example as well as the successful cases. The printed `price-dependent` count is how often an apparently irrelevant slot still affects the allowance. A jump that happens on the last child may skip zero siblings.

```bash
cd "$R"
python3 -I "$D/versions.py" restore backjump "$W/backjump"
A="$D/results/requirements/backjump"
mkdir -p "$W/jump"
(
  cd "$W/backjump/v2"
  sbcl --script "$D/joint-check.lisp" > "$W/jump/plain.tsv"
  sbcl --script "$D/jump-check.lisp" single > "$W/jump/jumpSingle.tsv"
  sbcl --script "$D/jump-check.lisp" > "$W/jump/jumpExact.tsv"
  sbcl --script "$D/jump-scale.lisp" > "$W/jump/jumpScaleRun.tsv"
)
python3 -I "$D/jump-negative.py" "$W/backjump" > "$W/jump/negative.tsv"
diff -qr "$W/jump" "$A"
cmp "$W/jump/plain.tsv" "$D/results/requirements/typed-joint.tsv"
```

The one-slot check uses the exhaustive comparison with the same small grammars as before. For two or three slots the reference enumerates every allowed joint assignment. Within each query, the new checks require the same complete winning terms in all six methods, plus agreement with the reference on existence and minimal price. The separate growth experiment enumerates the literal product through five slots. For six through ten it uses the known feasible minimum or contradiction in the construction and compares entire answers across methods.

The [service comparison](results/requirements/jump-service) reuses the
same four generators and the eight pairs of suite and library condition.
The validator requires the entire tree control, including costs and
returned expressions, to match the original `typed` results. It retains
every changed verdict or program. The final row for each group compares
`root-jump` to `root` directly. The `d-paid` column measures part of
the work already included in `paid`.

```bash
cd "$R"
python3 -I "$D/jump-service.py" "$W/jump-service/run" --tree "$W/backjump" --jobs 4
diff -qr "$W/jump-service/run" "$D/results/requirements/jump-service"
```

### Evidence inherited from a parent problem

Run the [prefix probe](prefix-credit.lisp) under the release that
preceded the repair and under `memoCredit`. It uses the actual prefix
constructor, offer, finalization and memo routines. The printed
`credit` belongs to the larger problem. The smaller problem must still
decline. `mode aliases` is true when disabling the prefix route leaves
the key unchanged.

```bash
cd "$R"
for pair in observer:before memoCredit:after
do
  tag=${pair%:*}
  when=${pair#*:}
  python3 -I "$D/versions.py" restore "$tag" "$W/credit-$when"
  (cd "$W/credit-$when/v2" && sbcl --script "$D/prefix-credit.lisp") \
    | cmp - "$D/results/contracts/prefix-$when.txt"
done
```

## Prefix observations and competing searches

`foldLinks` is the factorial experiment. `series` runs the old
ordering and old pricing. `price` only changes the price.
`parallel` changes only the schedule. `race` changes both. `grid`
disables the prefix proposal. `off` runs the ordinary solver.
`select` additionally enables trace refinement with input selection.
The chain panel and the original development sample have the same
final checks. The `fresh` files include 128 trace controls as well as
the 128 last-value tasks. The [frame table](results/requirements/prefix/links/frames.tsv)
measures every suggested transition using the reference function.
`depends` means syntactic access to the input list. The `false`
column counts actual disagreements.

```bash
cd "$R"
P="$D/results/requirements/prefix"
python3 -I "$D/versions.py" restore foldLinks "$W/foldLinks"
python3 -I "$D/versions.py" restore foldSchedule "$W/foldSchedule"
python3 -I "$D/prefix-trial.py" "$W/folds/links" --tree "$W/foldLinks" --jobs 2
diff -qr "$P/links" "$W/folds/links"
python3 -I "$D/prefix-trial.py" "$W/folds/general" --tree "$W/foldLinks" --jobs 3 --transfer
diff -qr "$P/general" "$W/folds/general"
(
  cd "$W/foldSchedule/v2"
  sbcl --script "$D/prefix-study.lisp" race generated "$W/folds/special/chain.sexp" \
    0 1 5000000 off select > "$W/folds/registered.tsv"
)
cmp "$W/folds/registered.tsv" "$P/registered.tsv"
sed 's/\tprefix-fold\t/\tfold\t/g' "$P/registered.tsv" | cmp - "$P/links/race/chain.tsv"
```

The last run uses the integrated code, which always has the changed
accounting and separate proposals. The trial switches for isolating
these changes have been removed. It also includes the memo repair.
The final comparison requires strict identity after merging just the
two winning-route names.

## Learning an open computation

The [input builder](sketch-data.py) reads every visit by `:select`
from the `typed` experiment. It writes a program to a teaching file only
when it passed both held-out checks. The other files include the known
generator bodies for verifying the examples. Never pass the latter
files to the learner. These experiments use the same VM, full solver
and judge conventions as the earlier recurrence study. The integers
used as random seeds are identifiers.

```bash
cd "$R"
K="$D/results/requirements/sketch"
Q="$W/sketch"
mkdir -p "$Q"
python3 -I "$D/sketch-data.py" "$Q/teacher"
cmp "$K/checks/teachers.tsv" "$Q/teacher/cost.tsv"
teachers=("$Q/teacher/"*-teachers.sexp)
for pin in sketchList sketchSupport sketchServe sketchScope sketchBank
do
  python3 -I "$D/versions.py" restore "$pin" "$Q/$pin"
done
for test in 'sketchList ctFirstReplay' 'sketchSupport ctSecondReplay'
do
  read -r pin title <<< "$test"
  (cd "$Q/$pin/v2" && sbcl --dynamic-space-size 10000 --script "$D/sketch-census.lisp" "${teachers[@]}") \
    > "$Q/$title.tsv" 2> "$Q/$title.log"
  for suffix in tsv log
  do
    cmp "$K/checks/$title.$suffix" "$Q/$title.$suffix"
  done
done
cmp "$Q/ctFirstReplay.tsv" "$Q/ctSecondReplay.tsv"
(cd "$Q/sketchServe/v2" && sbcl --script "$D/sketch-check.lisp" early) \
  | cmp - "$K/checks/ctSanityEarlyCheck.tsv"
(cd "$Q/sketchBank/v2" && sbcl --script "$D/sketch-check.lisp") \
  | cmp - "$K/checks/ctSanity6.tsv"
(cd "$Q/sketchBank/v2" && sbcl --dynamic-space-size 10000 --script "$D/sketch-coverage.lisp" \
  inventory "${teachers[@]}") > "$Q/ctVocabulary.tsv" 2> "$Q/ctVocabulary.log"
cmp "$K/checks/ctVocabulary.tsv" "$Q/ctVocabulary.tsv"
cmp "$K/checks/ctVocabulary.log" "$Q/ctVocabulary.log"
```

The census groups normalized expressions by their input and result
types. `support` counts distinct training programs contributing to a
pair. `fixed` counts nodes, including binders, outside the holes.
`languages` gives unit terminals and operator names for each hole in
order. The scope test constructs its own teachers, uses exact
multiplicities and exercises an interrupted rival check. Its last
two columns give the price in choices for the held term and the cells
spent by this route.

### Ranking, review and the width of a slot

```bash
cd "$R"
python3 -I "$D/sketch-experiment.py" "$Q/pilot" --tree "$Q/sketchServe" \
  --samples "$Q/development" --seed 20261230 --teachers "$Q/teacher" --jobs 4
diff -qr "$K/pilot" "$Q/pilot"
for test in 'sketchScope ctTry7' 'sketchBank ctTry8'
do
  read -r pin title <<< "$test"
  (cd "$Q/$pin/v2" && sbcl --dynamic-space-size 10000 --script "$D/sketch-test.lisp" \
    "$Q/development/pairs.sexp" 0 16 5000000 off,first,root,wide,closed,wide-root "${teachers[@]}") \
    | cut -f1-36 | cmp - "$K/checks/$title.tsv"
done
```

The pilot compares one leading expression (`first`), the first
one-hole proposal (`single`), four proposals in score order (`score`),
four with at least three slots (`many`), and four by program frequency
(`support`). `both` adds question sharing and jumps to `score`. `root`
and `first-jump` add these interventions separately to `first`.
The 18-case comparison uses the same two controls for the proposed
vocabulary. `sketchScope` tries closing types over the whole naming
alphabet. `sketchBank` uses only the ordinary bank and conditional
productions. Compare the 36 fields collected in the original check.
Later drivers also count started and completed rival scans.

### Reproduce development and reserved service

The same solver, vocabulary limit, task-level memo, checker and
5M-cell budget apply to every column. `off` uses the earlier
`:select` solver without a pattern book. `grid` disables the prefix
proposal. `grid-…` applies the named treatment with that same
proposal disabled. `closed` charges for trying the prior programs as
they were. `wide` keeps the learned context and uses the ordinary
slot grammar. `joint` and `guarded` are alternative solver settings
without a book. Repeated learning in different processes is for
isolation. The one-time cost is billed once per hypothetical service.

```bash
cd "$R"
python3 -I "$D/sketch-experiment.py" "$Q/validation" --tree "$Q/sketchBank" \
  --samples "$Q/development" --teachers "$Q/teacher" --jobs 4 \
  --methods off grid closed first root wide grid-closed grid-first grid-root grid-wide
python3 -I "$D/sketch-experiment.py" "$Q/reserved" --tree "$Q/sketchBank" \
  --samples "$Q/fresh" --seed 20261226 --teachers "$Q/teacher" --jobs 3 \
  --methods off root grid grid-joint grid-guarded grid-root grid-first grid-wide grid-closed
for pair in validation:development reserved:fresh
do
  target="$Q/${pair%:*}"
  (cd "$Q/sketchBank/v2" && sbcl --dynamic-space-size 10000 --script "$D/sketch-coverage.lisp" \
    "$Q/${pair#*:}/" "${teachers[@]}") > "$target/coverage.tsv" 2> "$target/coverage.log"
  python3 -I "$D/sketch-detail.py" "$target" "$target/coverage.tsv" "$Q/ctVocabulary.tsv" "$Q/teacher"
  diff -qr "$K/${pair%:*}" "$target"
done
```

Each file with a numeric suffix is one shard. `totals.tsv` uses `off`
as baseline and `grid.tsv` uses `grid`. `s-paid` and `demands`
are portions of the account. `s-tested` counts tried assignments
or whole prior programs. `choices` for an open proposal is the size
of the product through the winning level, before the route factor.
`won` counts the named route, even if the answer was later withdrawn.
`usage.tsv` records each such visit. `sources.tsv` compares the
fillings of that route with those of earlier programs using the same
context and parameter order. A nominally new piece can be semantically
equivalent to an earlier one. `coverage.tsv` counts prior programs that
fit the 16 given rows and all 208 rows. `overlap.tsv` splits on those
counts and `cost.tsv` also bills the original teaching searches,
verification and extraction. Its panel count assumes the same savings
on independent future visits. It is a projection.

### Unrelated service

```bash
cd "$R"
python3 -I "$D/sketch-public.py" "$Q/public" --tree "$Q/sketchBank" \
  --teachers "$Q/teacher" --jobs 2
diff -qr "$K/public" "$Q/public"
```

The public checker requires equality with the per-task, no-book
`:select` results under `typed` for answers, charges and verdicts.
It reports the same 1,487 visits with and without a library.
`eligible` describes a signature represented in the book. Actual use
depends on the scheduler as well. The separate external judge for
these public panels is excluded from service work.

## From aligned programs to an ordinary dictionary

Use `Q` from the preceding pattern experiment. The instance
ordinals here follow the order of the four panels below. The training samples were
produced by solving and checking the 1,184 earlier tasks. Each
learner starts from the 762 checked solutions. These commands do
not require a compiler or a solver for linear programs in addition
to the usual SBCL and Python.

```bash
cd "$R"
L="$W/bindings"
B="$D/results/requirements/bindings"
sources=("$Q/teacher/"{recurrences,extra,pairs,selectors}-teachers.sexp)
mkdir -p "$L/original" "$L/packed"
for v in liftOffers packedCalls dictionary
do
  python3 -I "$D/versions.py" restore "$v" "$L/$v"
done
(
  cd "$L/liftOffers/v2"
  sbcl --dynamic-space-size 6500 --script "$D/lift-learn.lisp" "$L/original" 30000000 \
    "${sources[@]}" > "$L/original.log"
  cmp "$L/original.log" "$B/original.log"
)
(
  cd "$L/packedCalls/v2"
  sbcl --dynamic-space-size 6500 --script "$D/lift-learn.lisp" "$L/packed" 1000000 \
    "${sources[@]}" > "$L/packed/learn.log"
)
diff -qr "$L/packed" "$B/packed"
cmp "$L/original/lots.tsv" "$L/packed/lots.tsv"
diff <(cut -f1,3- "$L/original/offers.tsv") <(cut -f1,3- "$L/packed/offers.tsv")
(
  cd "$L/dictionary/v2"
  sbcl --script "$D/packing-check.lisp" | cmp - "$B/check.txt"
)
python3 -I "$D/packing-proof.py" "$L/packed" "$B/prices.tsv" | cmp - "$B/proof.tsv"
```

`liftOffers` and `packedCalls` differ only in the dictionary
optimizer. `dictionary` has the production optimizer without the
experimental generator or consumer. `packing-check.lisp` includes
the old search as a control against independent exhaustive subset
enumeration. The triples have three possible nonempty supports
on two sites, three profit levels and two slopes per proposal. The
larger panels also include empty masks, spans beyond a machine word
and several changes of code width.

`lots.tsv` contains all support masks, prices and slopes. Bit zero
corresponds to the first source. In `prices.tsv` site zero means
the price for **one slot** and source numbering starts at one.
Unlisted prices are zero. The provided prices suffice to certify
the global maximum over the candidate list. To independently
*find* prices, install SciPy in the interpreter you use and run
`python3 -I "$D/packing-proof.py" "$L/packed" "$L/alternate.tsv" --extract`.
The verifier uses exact fractions. Several vectors of prices can
give the same bound. The LP solver and these audit scripts play no
role in kernel selection.

The final check reprices the entire collection and reruns every
changed application in a single scope. Reparse each program and
its variables in that scope. The codec identifies leaves by term
identity. A fresh kernel has a separate intern table. This matters
even if two terms have identical printed names.

## Learning the missing arguments of a library call

Reuse the one-hour X5 checkpoints (`X`) and the `challenge` and
`nested` panels under `E` from the relation comparisons. The trial
model is restored independently. The `packedCalls` and `openMeasured`
implementations share the same service code. These comparisons
predate the new extractor.

```bash
cd "$R"
C="$W/callback"
F="$D/results/requirements/callback"
mkdir -p "$C"
python3 -I "$D/versions.py" restore openMeasured "$C/tree"
(
  cd "$C/tree/v2"
  sbcl --dynamic-space-size 6500 --script "$D/callback-check.lisp" | cmp - "$F/check.txt"
  sbcl --dynamic-space-size 6500 --script "$D/callback-inventory.lisp" "$X" \
    b1901 b2919 t1901 t2919 | cmp - "$F/inventory.tsv"
)
for panel in challenge nested
do
  python3 -I "$D/responses.py" "$E/$panel" "$C/raw-$panel" "$C/$panel" \
    --states "$X" --run "$C/tree/v2" --script callback-study.lisp --jobs 2 \
    --modes native trace select both --compare "$F/$panel"
done
python3 -I "$D/callback-report.py" "$C"
cmp "$C/paired.tsv" "$F/paired.tsv"
cmp "$C/changes.tsv" "$F/changes.tsv"
```

`callback-check.lisp` supplies a definition as an intervention.
It checks finite-oracle refinement and cutoff accounting separately
from the archived-model comparison. `callback-inventory.lisp`
distinguishes the deployed names from the proposal archive at the
same checkpoint. In `probes.tsv.xz` the observation route's
work is `route`. Additional callback work is `paid`. Each is
included in `cells`. The shared `responses.py` reports route
wins for the linear method. Use `paired.tsv` for the callback
method and its matching reference in each of the two settings.
It uses `cells + verify`, excluding setup and independent scoring.
Raw timing can change and is excluded in `--compare`.

## Solving with the acquired definitions

Keep `L`, `B`, `Q`, `K`, `teachers`, `sources` and the outputs of
the acquisition steps. The development panel here used the earlier
20261230 draw. Generate a new second panel independently. The
coverage audit loads all teachers and checks the whole term. It
runs outside the service kernel. The two orders of teacher files
are intentional. Training uses panel order. Coverage uses the
alphabetical order in the earlier coverage test.

```bash
cd "$R"
python3 -I -c 'from pathlib import Path
import sys, runpy
runpy.run_path(sys.argv[1])["generate"](Path(sys.argv[2]), 20270104)' \
  "$D/sketch-experiment.py" "$L/fresh-data"
(cd "$Q/sketchBank/v2" && sbcl --dynamic-space-size 10000 --script "$D/sketch-coverage.lisp" \
  "$L/fresh-data/" "${teachers[@]}") > "$L/coverage.tsv" 2> "$L/coverage.log"
cmp "$L/coverage.tsv" "$B/coverage.tsv"
cmp "$L/coverage.log" "$B/coverage.log"

python3 -I "$D/versions.py" restore traceReview "$L/traceReview"
(cd "$L/traceReview/v2" && sbcl --script "$D/lift-disagreement.lisp") | cmp - "$B/disagree.log"
for panel in development fresh
do
  samples="$Q/development"
  check="$K/validation/coverage.tsv"
  if [[ $panel = fresh ]]
  then
    samples="$L/fresh-data"
    check="$L/coverage.tsv"
  fi
  args=(--library "$L/packed/learned.sexp" --samples "$samples" --jobs 4)
  python3 -I "$D/lift-run.py" "$L/$panel" --tree "$L/packedCalls" "${args[@]}"
  python3 -I "$D/lift-report.py" "$L/$panel" "$check"
  diff -qr "$L/$panel" "$B/$panel"
  python3 -I "$D/lift-run.py" "$L/review-$panel" --tree "$L/traceReview" "${args[@]}" \
    --script lift-review.lisp --methods full branch-full complete-full \
      select-full branch-select-full complete-select-full
  python3 -I "$D/lift-review.py" "$L/review-$panel" "$L/$panel"
  diff -qr "$L/review-$panel" "$B/review-$panel"
done
python3 -I "$D/lift-replay.py" "$L/fresh" "$B/prefixes.tsv"
```

To check the archive without running the solver, run `lift-run.py`
on each of the first two output directories by itself and rerun the
two report scripts on copies. The last command checks the completed
lines of the interrupted trial against hashes captured from it.

Each row is a separate solve. `work` includes `demands` and `c-paid`.
`paid` includes `work` and the additional checking. `judge` identifies
the independent cost of scoring returned answers. `c-held` counts
provisional offers. `winner` can name an offer that never becomes a
returned answer. `program`, `used`, `name` and `width` refer to
returned terms, with the last two describing the outermost call.
`c-separate` in the extended review is included in `c-paid`. `c-extra`
counts additional terms, and `c-interrupted` counts incomplete reviews.
`lift-review.py` first requires exact agreement of every original
column for both controls. Reported net savings in `cost.tsv` use the
recorded acquisition and extraction, excluding the independent overlap
study and the service judge. The `panels` column extrapolates identical
demand. It cannot establish that the savings will persist.

## Finite questions about the missing arguments

Continue with `L`, `B` and the material above. `traceExact`
adds the exact-refinement repair to `traceReview`. The first
historical run stopped when the logger encountered a report
of inconsistent data. Rerunning that shard for diagnosis allows
the report to be written. `--historical` lets the collector
accept those rows for comparison. The repaired trial rejects
any such report. The comparison checks a hash of the first
1,937 completed rows in that shard plus the header. `repair.tsv`
includes all methods, with and without the correction.
`incidents.tsv` records the six exceptions separately.

```bash
cd "$R"
python3 -I "$D/versions.py" restore traceExact "$L/traceExact"
python3 -I "$D/lift-oracle.py" "$L/teacher-queries" --compare "$L/fresh-data" \
    | cmp - "$B/oracle.tsv"
for phase in before after
do
  options=()
  if [[ $phase = before ]]
  then
    pin=traceReview
    name=qoLegacy
    options=(--historical)
  else
    pin=traceExact
    name=qoSecond
  fi
  (cd "$L/$pin/v2" && sbcl --script "$D/refinement-check.lisp") \
      | cmp - "$B/refinement-$phase.txt"
  python3 -I "$D/lift-oracle-run.py" "$L/$name" --tree "$L/$pin" \
    --library "$L/packed/learned.sexp" --samples "$L/teacher-queries" --jobs 6 "${options[@]}"
done
python3 -I "$D/lift-oracle-compare.py" "$L/qoLegacy" "$L/qoSecond"
python3 -I "$D/lift-oracle-report.py" "$L/qoSecond"
diff -qr "$L/qoLegacy" "$B/qoLegacy"
diff -qr "$L/qoSecond" "$B/qoSecond"
```

`lift-oracle.py` regenerates each original task byte for byte, then
drops recipe metadata. It checks the generating program on the
demonstrations and excludes the input sequences of all three
original panels. Its extra seeds start at 20270118. Column
`oracle` charges for validation of hypotheses on the finite teacher,
including the search for a counterexample. `labels` counts
observations actually added to the problem. The seven-label control
adds all seven before the first search. `paid` includes costs of the
searches, their reviews, checks against the teacher and any
reconsideration. `judge` counts final tests of consistent solutions,
separately. `off` in `totals.tsv` comes from the ordinary experiment
above, without a teacher. Its verification has a different budget
convention. Use `single` for the control inside the refinement driver.
The `full` solver here includes input selection. The `branch`
solver adds a search for other call traces.

For an archive-only check, copy both result directories and run
`lift-oracle-run.py` on each with just the output argument (plus
`--historical` for `qoLegacy`). Rebuild the reports with the final
two Python commands and compare directories.

## Tracing the effect of a change in local search through X5

Start with [the independent trace population](#independent-population-for-the-trace-experiment).
Keep a fresh restored tree for each route below. For a replay of
recorded measurements only the first command is needed after restoration.

```bash
python3 -I "$D/hourly.py" observed "$W/observations" "$W/trace-tables" \
  --read "$D/results/trace-x5" --jobs 2
```

This verifies the stored digests, expands the four raw runs into the
restored tree and reproduces the per-hour analyses. In
`observation/paths.tsv`, `t` trains with the earlier search and `i`
trains with input selection. The suffix gives the setting at service.
The two `train` columns change the learner with the service switch
fixed. The two `serve` columns toggle the switch on each learned model.
`interaction` is the second service difference minus the first one.
A positive difference in `paid` means more work.
`inside.tsv` covers training jobs. `outside.tsv` covers scored
tasks. The work on the trace search is already part of each total.
`changes.tsv` lists decisions whose verdict or program changes
under a local switch. The same pair of input regimes stays together
in each uncertainty draw.

The [release analysis](x5-releases.md#when-a-local-change-alters-the-learned-dictionary)
uses the same [birth and vote counts](#follow-a-definition-into-service)
as the crossed study. After the `--read` step, run

```bash
python3 -I "$D/hourly-overview.py" "$W/trace-tables" "$W/trace-overview"
python3 -I "$D/release-path.py" "$W/observations" "$W/trace-tables" "$W/trace-path"
for t in overview path; do
  (cd "$W/trace-$t" && sha256sum --quiet -c "$D/results/trace-x5/$t/SHA256SUMS")
done
```

In `paired.tsv`, `enable` compares the ordinary solver to input
selection, `guard` compares it to the guarded solver and `choose`
compares the latter two. The `joint` rows compare t and i with their
own solvers. To see which repeated changes are the same task, filter
`changes.tsv` on `test` and differing verdicts and group by `task`.

To repeat the learning and all scoring from scratch, run the following.
Run learners concurrently only if the machine can accommodate them.
The ordering below is serial. A real-time repeat will stop at slightly
different jobs. To replicate a particular boundary use the cumulative
job counts from `observation/training.tsv` with `--steps` in place
of `--train`. The resulting `state.sexp` can be scored with
`gates/x5-score.py --checkpoint state`. See [observed.py](observed.py)
for the exact score arguments at the corresponding boundary.

```bash
python3 -I "$D/versions.py" restore observations "$W/trace-repeat" --replica "$W/observations-data"
(
  cd "$W/trace-repeat/v2"
  for seed in 23873 29641; do
    for variant in t i; do
      python3 -I "$D/observed.py" "$variant" "$seed" --train
      for key in h{01..10} c30000000000 c240000000000; do
        if test -s "gates/results/$variant$seed/$key.sexp"; then
          python3 -I "$D/observed.py" "$variant" "$seed" --score "$key" --jobs 2
        fi
      done
    done
  done
)
python3 -I "$D/hourly.py" observed "$W/trace-repeat" "$W/trace-results" --pack --jobs 2
```
## Functions as learned arguments

### Generate the challenge population

Use the task preparation at the top of this guide. The generator
takes its X5 file writer and catalog source from the repository.
The pinned restore verifies the resulting input hashes, including
the separate streams that never enter training. The VM comparison
is independent of the learner.

```bash
python3 -I "$D/make-functions.py" "$W/population" v2/gates/make-x5-tasks.py > "$W/generated.txt"
(cd "$W/population" && sha256sum -c --quiet SHA256SUMS)
python3 -I "$D/versions.py" restore quotientCalls "$W/functions" --replica "$W/population"
python3 -I "$D/functions-check.py" "$W/population" "$W/functions" > "$W/vm.tsv"
diff "$D/results/functions-pilot/generated.txt" "$W/generated.txt"
diff "$D/results/functions-pilot/vm.tsv" "$W/vm.tsv"
```

`integrated` is the original training kernel. `integratedScore`
differs in the scorer, which checks the explicitly declared number
of matched pairs. The standard population still expects 240 pairs.
The functions study passes `--expressions 128`. A three-pair smoke
test used `--limit 3` at 1M after the original scorer rejected the
new population. This exercised labels, both regimes and serialization.
No pair from that check was removed or used to change the solver.

### Reproduce the refused offer in training

```bash
C="$D/results/functions-pilot"
(cd "$C" && sha256sum -c --quiet SHA256SUMS)
python3 -I "$D/versions.py" restore integratedScore "$W/functions-old" --replica "$W/population"
tar -xJf "$C/states.tar.xz" -C "$W/functions-old/v2/gates/results"
python3 -I "$D/functions-pilot.py" "$W/functions-old/v2" "$W/functions/v2" "$W/refusal"
diff "$C/replay.txt" "$W/refusal/replay.txt"
diff "$C/stopped.tsv" "$W/refusal/stopped.tsv"
```

The script checks each interrupted learner and committed journal prefix.
It copies the failing learner into a temporary directory and replays
jobs 990 through 1204 with the historical kernel. It then runs the next
job on two copies of the **same** checkpoint. Only the diagnostic uses
the old identity for both runs, after checking that the sole change in
the training fingerprint inputs is `synth.lisp`. It checks the refused
program and the later miss. No diagnostic state enters a learning run.
The smaller test `test-quotient-is-the-call-interface` in
[bindings.lisp](../../v2/tests/bindings.lisp) is included in `make -C v2 test`.

### Restore the eight scored learners

Use separate trees for the recorded releases and any new learning
run. `hourly.py` expands all the published checkpoints into
`gates/results` and checks the digests, score arms, training receipts,
ablation tables and derived summaries. Keep `$W/functions-release`
available for the separate timing comparison below.

```bash
python3 -I "$D/versions.py" restore quotientCalls "$W/functions-release" --replica "$W/population"
python3 -I "$D/hourly.py" integrated "$W/functions-release" "$W/function-tables" \
  --read "$D/results/functions-x5" --jobs 2
```

The four treatments in each order are `n` with neither change,
`o` with joint calls, `l` with learned arguments and `f` with both.
They share the earlier input-selection method, separate dictionaries
and general-first admission. The first pair of letters in a contrast
gives the direction of comparison. The `functions/factorial.tsv`
rows distinguish the actual release (`full`) and two interventions
on service (`on` and `off`). The `interaction` column is
`f - l - o + n`. A positive paid contrast is additional work.
`functions/alignment.tsv` counts calls from earlier learned programs
to definitions as well as the definitions that were released.
`functions/changes.tsv` lists the associated changes of decision.
Use `inside.tsv` for training and `outside.tsv` for service.
The position of a task in the original X5 suite plays no role
in this population.

For a fresh repeat, each `--train` call below is ten hours.
For a particular recorded boundary use `--steps N` and the
cumulative count from `functions/training.tsv` in a fresh tree.
`state.sexp` will then be the last release. A wall-clock repeat
can end at different jobs. Keep the paired inputs together when
estimating uncertainty.

```bash
python3 -I "$D/versions.py" restore quotientCalls "$W/functions-repeat" --replica "$W/population"
(
  cd "$W/functions-repeat/v2"
  for seed in 31981 36913; do
    for variant in n o l f; do
      python3 -I "$D/integrated.py" "$variant" "$seed" --train
      for key in h{01..10} c30000000000 c240000000000; do
        if test -s "gates/results/$variant$seed/$key.sexp"; then
          python3 -I "$D/integrated.py" "$variant" "$seed" --score "$key" --jobs 2
        fi
      done
    done
  done
)
python3 -I "$D/hourly.py" integrated "$W/functions-repeat" "$W/function-results" --pack --jobs 2
```

### From a common body to a new function argument

```bash
(cd "$W/functions/v2" && sbcl --script "$D/callback-loop.lisp") > "$W/scan.txt"
diff "$D/results/functions-pilot/scan.txt" "$W/scan.txt"
```

### Isolate each definition on the module panel

These are the two development learners. Keep the ten-hour learners
in a separate directory. Use the functions population generated above.

```bash
A="$D/results/isolated"
B="$D/results/inactive"
(cd "$A" && sha256sum -c --quiet SHA256SUMS)
(cd "$B" && sha256sum -c --quiet SHA256SUMS)
python3 -I "$D/versions.py" restore quotientCalls "$W/panel" --replica "$W/population"
V="$W/panel/v2"
tar -xJf "$A/states.tar.xz" -C "$V/gates/results"
python3 -I "$D/isolated.py" "$V" "$W/individual" --run
python3 -I "$D/inactive.py" "$V" "$W/individual" "$W/absent" --run
python3 -I "$D/verify-panels.py" "$A" "$W/individual"
python3 -I "$D/verify-panels.py" "$B" "$W/absent"
```

Alternatively omit the extraction step and pass `--train` with
`--run` in the first command running `isolated.py`. This starts two
1,600-job runs from scratch. `--pack PATH` archives new states and
receipts. The verifier ignores only clock fields. The raw rows hold
paired verdicts, solve work and use indicators in the returned order
of the module panel. In `totals.tsv`, `passes` and `passing_calls`
count single-name trials and passing single-name trials with any
checked use, respectively. `wide` means all the definitions of one
class together, at the same final checkpoint. `nominated` refers to
the actual training journal.

### Observe the first change in scheduling

The following diagnostic runs in a fresh SBCL process. It wraps the
cost function, records each root choice with the accumulated work,
returns the original price and restores the unmodified function.
It uses a held validation example from the above development panel,
with the two explicit higher-order routes disabled. Both orders must
give the same cost trace within each treatment.

```bash
P="$V/gates/results/v45247"
H=$(sha256sum "$P/manifest.json" | cut -c1-64)
(cd "$V" && sbcl --script "$D/trace-inactive.lisp" "$P/state.sexp" "$H") > "$W/before.tsv"
diff "$D/results/positions/before.tsv" "$W/before.tsv"
```


## Carrying failures through oracle refinement

Use the functions population generated above to restore the pinned
tree. The teacher experiments themselves read only their own cases
and the previously acquired dictionary. There are no X5 challenge
inputs to the solver. Start in the repository root. The two Lisp
checks also work directly in `v2`.

```bash
B="$D/results/requirements/bindings"
N="$B/persist"
T="$W/refutations"
python3 -I "$D/versions.py" restore refutations "$T" --replica "$W/population"
(cd "$N" && sha256sum -c --quiet SHA256SUMS)
(cd "$T/v2" && sbcl --script "$D/retained-check.lisp") | cmp - "$N/enumeration.tsv"
(cd "$T/v2" && sbcl --script "$D/retained-invalidation.lisp") | cmp - "$N/boundaries.txt"
for s in pilot replication
do
  R0="$W/evidence-$s"
  mkdir -p "$R0"
  tar -xJf "$N/$s/raw.tar.xz" -C "$R0"
  flags=()
  if [[ $s = pilot ]]; then flags=(--pilot); fi
  python3 -I "$D/retained-report.py" "$R0" "$R0" "${flags[@]}"
  diff "$N/$s/summary.tsv" "$R0/summary.tsv"
  diff "$N/$s/changes.tsv" "$R0/changes.tsv"
done
python3 -I "$D/retained-vs-old.py" "$W/evidence-pilot" "$B/qoSecond" "$W/vs-old.tsv"
diff "$N/legacy.tsv" "$W/vs-old.tsv"
python3 -I "$D/retained-overlap.py" "$W/overlap" --results "$W/evidence-replication"
diff "$N/replication/teachers.tsv" "$W/overlap/teachers.tsv"
diff "$N/replication/overlap.tsv" "$W/overlap/overlap.tsv"
```

To generate all 28,416 solves again, start with fresh output
directories. A full regeneration of `packed/learned.sexp` is
described under [solving with the acquired definitions](#solving-with-the-acquired-definitions).

```bash
python3 -I "$D/lift-oracle.py" "$W/examples-pilot" | cmp - "$B/oracle.tsv"
python3 -I "$D/lift-oracle.py" "$W/examples-replication" --seed 20270317 --extra 20270324 \
  | cmp - "$N/replication/oracle.tsv"
for s in pilot replication
do
  python3 -I "$D/retained-run.py" "$W/repeat-$s" --samples "$W/examples-$s" \
    --tree "$T" --library "$B/packed/learned.sexp" --shards 2 --jobs 3
  python3 -I "$D/retained-archive.py" "$W/repeat-$s" --compare "$W/evidence-$s"
done
```

The comparison excludes CPU time and allocator readings, which
are included in the raw tables. `paid` includes the oracle and
retention work, with separate rows in the summary for each
comparison to the solver's own fresh run. `overhead` is included
in that amount. `judge` is separate. `matched` counts consumed
search contexts and `n_matched` counts affected decisions. Each
decision can cover several refinement rounds. `changes.tsv`
includes program or label-count changes even at identical verdicts.
The first dataset is the full earlier sample. Only the additional
`minus-pilot` summary omits the 32 development cases.


## Position search and placement of function arguments

Keep the original development kernel `V="$W/panel/v2"`, with
`v45247` and `v50417` restored under its `gates/results` as in
[the panel experiment](#isolate-each-definition-on-the-module-panel).
All replacement solvers use the same original population. The
position trials need no learning. To check historical data and then
regenerate the interventions use the following in Bash.

```bash
K="$W/kernels"
P="$D/results/positions"
M="$P/maps"
mkdir -p "$K" "$W/maps/raw"
for tag in quotientCalls groundMaps localMaps placed quotedMaps reservedMaps noMaps boundedMaps boundedQuote \
           mapCuts mapBaseLeaves mapLeaves levelBase levelMaps padBase padMaps coarseCalls probes
do
  python3 -I "$D/versions.py" restore "$tag" "$K/$tag" --replica "$W/population"
done
for tag in groundMaps localMaps placed
do
  T="$K/$tag/v2"
  O="$W/comparison-$tag"
  python3 -I "$D/isolated.py" "$V" "$O/isolated" --solver "$T" --run
  python3 -I "$D/inactive.py" "$V" "$O/isolated" "$O/inactive" --solver "$T" --run
  for x in isolated inactive
  do
    python3 -I "$D/verify-panels.py" "$P/$tag/$x" "$O/$x"
  done
done
A="$V/gates/results/v45247"
H=$(sha256sum "$A/manifest.json" | cut -c1-64)
(cd "$K/placed/v2" && sbcl --script "$D/trace-inactive.lisp" "$A/state.sexp" "$H") | cmp - "$P/after.tsv"
variants=(mapCuts mapBaseLeaves mapLeaves levelBase levelMaps padBase padMaps)
for tag in quotientCalls placed quotedMaps reservedMaps noMaps boundedMaps boundedQuote "${variants[@]}"
do
  (cd "$K/$tag/v2" && sbcl --script "$D/map-trials.lisp") > "$W/maps/raw/$tag.tsv"
  cmp "$M/raw/$tag.tsv" "$W/maps/raw/$tag.tsv"
done
python3 -I "$D/map-report.py" "$W/maps/raw" "$W/maps" "${variants[@]/#/--extra=}"
for f in service versus-empty
do
  cmp "$M/$f.tsv" "$W/maps/$f.tsv"
done
(cd "$K/padMaps/v2" && sbcl --script "$D/map-proof.lisp") | cmp - "$M/equality.tsv"
for tag in placed mapLeaves levelMaps padMaps
do
  (cd "$K/$tag/v2" && sbcl --script "$D/map-diagnose.lisp") | cmp - "$M/diagnosis-$tag.txt"
done
for tag in mapCuts mapLeaves levelMaps padMaps
do
  file="$W/maps/uses-$tag.tsv"
  (cd "$K/$tag/v2" && sbcl --script "$D/map-uses.lisp" "$file") > "$W/maps/cols-$tag.tsv"
  cmp "$M/uses-$tag.tsv" "$file"
  awk 'NR==1 || NR%2==0' "$M/raw/$tag.tsv" | cmp - "$W/maps/cols-$tag.tsv"
done
```

A hint adds a definition requiring two input sequences. `first` is
the price before the first map attempt or −1 if none. `excess` is
the sum of local overruns, already included in paid cells. `uses`
measures only the empty-library condition. The last comparison
checks that observing intermediate conflicts leaves the outcome
and cost of every such decision unchanged.

## Ruling out impossible outputs

Start with the same `K`, `V` and `P` as above. For a quick check
without re-solving, regenerate the aggregates from the raw tables.

```bash
R0="$D/results/projected"
Y="$W/projected"
Q="$P/placed/isolated"
(cd "$R0" && sha256sum -c --quiet SHA256SUMS)
mkdir -p "$Y/origins" "$Y/module" "$Y/admission"
tar -xJf "$R0/origins.tar.xz" -C "$Y/origins"
diff "$R0/origins.tsv" "$Y/origins/index.tsv"
cp -r "$R0/module/raw" "$Y/module"
cp -r "$R0/admission/raw" "$Y/admission"
python3 -I "$D/projected-run.py" "$Q" "$Y/module"
python3 -I "$D/projected-detail.py" "$Q" "$Y/module" "$Y"
diff "$R0/changes.tsv" "$Y/changes.tsv"
diff "$R0/effects.tsv" "$Y/effects.tsv"
python3 -I "$D/admission-trial.py" "$Y/origins" "$Y/admission"
for f in module admission
do
  python3 -I "$D/verify-panels.py" "$R0/$f" "$Y/$f"
done
(cd "$K/coarseCalls/v2" && sbcl --script "$D/projected-check.lisp") | cmp - "$R0/proof.tsv"
```

For new solves and a full deterministic replay of the journal up
to the last campaign with a new function parameter, use fresh
paths. At the vote, the original service checks each outcome and
charge of the incumbent and the wide trial against the journal.
The larger 5M budget is an additional intervention. A proposal
in `all-lifted` is placed alongside the other inferred names, while
`lifted` is an isolated proposal. These columns refer to the
definitions discovered in that campaign. In the final-state panel
above the corresponding names come from the whole archive.

```bash
python3 -I "$D/projected-run.py" "$Q" "$W/new-module" --source "$W/panel" --solver "$K/coarseCalls"
python3 -I "$D/admission-replay.py" "$W/panel" "$D/results/isolated" "$W/new-origins"
diff "$R0/origins.tsv" "$W/new-origins/index.tsv"
python3 -I "$D/admission-trial.py" "$W/new-origins" "$W/new-admission" \
  --train "$W/panel" --placed "$K/placed" --projected "$K/coarseCalls" --jobs 2
for f in module admission
do
  python3 -I "$D/verify-panels.py" "$R0/$f" "$W/new-$f"
done
```


## Who retained the alternative?

Use the restored `functions-release` tree with the recorded hour-one
scores, and the same `population` as above. The first check rederives
the comparison from the saved replay. The second repeats all 2,048
decisions at the original prices with the counters separated.

```bash
X="$D/results/rivals"
(cd "$X" && sha256sum -c --quiet SHA256SUMS)
mkdir -p "$W/rival-tally"
cp -r "$X/raw" "$W/rival-tally"
python3 -I "$D/count-rivals.py" "$W/functions-release" "$W/rival-tally"
cmp "$X/comparison.tsv" "$W/rival-tally/comparison.tsv"
python3 -I "$D/versions.py" restore countRivals "$W/countRivals" --replica "$W/population"
python3 -I "$D/count-rivals.py" "$W/functions-release" "$W/rival-check" --solver "$W/countRivals"
cmp "$X/comparison.tsv" "$W/rival-check/comparison.tsv"
```

On each row the old `d-retained` must equal the new `d-retained`
plus `c-retained`. Apart from these counts, two explicit zero fields,
clock and allocator readings, all columns must agree. The old
integrated experiment reports this combined count as `shared_retained`.
In the off condition its only possible source is a paid call.
The historical checkpoints and scorer remain unchanged.


## Timing on additional validation questions

Restore the [eight scored learners](#restore-the-eight-scored-learners)
as `$W/functions-release` and [the comparison solvers](#position-search-and-placement-of-function-arguments)
under `$K`. The fixed dictionaries at 30B are the inputs to these
tests. Only validation data are evaluated. A check of the signed
tables and a full reproduction use the following commands.

```bash
P="$D/results/positions"
F="$W/functions-release"
G="$W/development"
(cd "$P" && sha256sum -c --quiet SHA256SUMS)
python3 -I "$D/make-functions.py" "$G" "$F/v2/gates/make-x5-tasks.py" --stream 0 --seed 20270301 \
  | cmp - "$P/generated.txt"
cmp "$G/SHA256SUMS" "$P/population.txt"
variants=(noMaps quotedMaps reservedMaps boundedMaps boundedQuote mapCuts levelBase levelMaps padBase padMaps)
solvers=()
for tag in "${variants[@]}"
do
  solvers+=(--extra "$tag" "$K/$tag")
done
python3 -I "$D/schedule-report.py" "$P/raw" "$G" "$W/population" "$P" "$D/results" "$W/tabulation" \
  "${variants[@]/#/--extra=}"
for f in controls outside changes
do
  diff "$P/$f.tsv" "$W/tabulation/$f.tsv"
done
python3 -I "$D/schedule-run.py" "$W/other-raw" "$G" "$F" "$K/groundMaps" "$K/localMaps" "$K/placed" \
  "${solvers[@]}" --jobs 2
diff -r "$W/other-raw" "$P/raw"
B="$F/v2/gates/results/n31981"
H=$(sha256sum "$B/manifest.json" | cut -c1-64)
for tree in "$F" "$K/placed"
do
  (cd "$tree/v2" && sbcl --script "$D/timing-case.lisp" "$G/validation.sexp" n31981 \
     "$B/c30000000000.sexp" "$H" 189)
done | cmp - "$P/example.tsv"
```

The first two rows in `example.tsv` use the old schedule, and
the second two use `placed`. The last three fields give the
reported evidence, the number of failing checks and the actual
program. `different` in `outside.tsv` excludes one teacher expression
already used in the earlier stream or validation sample. The
`paid` column in this study is the per-task search charge in the
module-panel trial. The verifier's own work never feeds back
to that search.


### Two additional draws for positions and projections

Use `F`, `G`, `K` and `W` from the previous section. Here `Q`
names the saved confirmation and `C` a new working directory.
The data supplied to the solver are from the two `validation.sexp`
files only. The earlier populations in the final command define
the expression exclusions. Generating the tasks also writes the
held-out files, which this experiment never solves.

```bash
Q="$D/results/confirmation-positions"
C="$W/confirmation"
mkdir -p "$C"
(cd "$Q" && sha256sum -c --quiet SHA256SUMS)
for s in 20270412 20270419
do
  python3 -I "$D/make-functions.py" "$C/draw-$s" "$F/v2/gates/make-x5-tasks.py" --stream 0 --seed "$s" \
    | cmp - "$Q/draw-$s.txt"
  cmp "$C/draw-$s/SHA256SUMS" "$Q/draw-$s.sha256"
done
python3 -I "$D/schedule-confirm.py" "$Q/raw" "$W/population" "$G" "$C" "$C/out"
diff -r "$Q/out" "$C/out"
for s in 20270412 20270419
do
  python3 -I "$D/schedule-run.py" "$C/raw/$s" "$C/draw-$s" "$F" "$F" "$F" "$F" --only --jobs 2 \
    --extra quotientCalls "$F" --extra boundedMaps "$K/boundedMaps" --extra padBase "$K/padBase" \
    --extra padMaps "$K/padMaps" --extra probes "$K/probes"
done
diff -r "$Q/raw" "$C/raw"
B="$F/v2/gates/results/n31981"
H=$(sha256sum "$B/manifest.json" | cut -c1-64)
for tag in "$F" "$K/probes"
do
  for id in 83 97
  do
    (cd "$tag/v2" && sbcl --dynamic-space-size 5400 --script "$D/timing-case.lisp" \
      "$C/draw-20270412/validation.sexp" n31981 "$B/c30000000000.sexp" "$H" "$id")
  done
done | cmp - "$Q/examples.tsv"
```

`unique` excludes a teacher if its printed expression has already
occurred on the earlier training or validation data, or occurs
more than once on the two new draws. `task_gain` counts questions
on which at least one of the dictionaries gained a checked answer.
It can overlap with `task_lost`. `branch` restricts the analysis
to runs with joint argument search enabled.


## Giving unused names an individual vote

Start with `D` the absolute path to this directory, a fresh `W`
and [the function population](#generate-the-challenge-population)
in `$W/population`. These releases used the original population.
Keep separate restored trees for each version. In the following
example `A` has the original votes and `B` repeats them while
remembering observed operators.

```bash
A="$W/pilot"
B="$W/priced"
P="$D/results/unseen"
T="$D/results/call-prices"
(cd "$P" && sha256sum --quiet -c SHA256SUMS)
(cd "$T" && sha256sum --quiet -c SHA256SUMS)
python3 -I "$D/versions.py" restore probes "$A" --replica "$W/population"
python3 -I "$D/versions.py" restore callPrices "$B" --replica "$W/population"
python3 -I "$D/unseen-report.py" "$A" "$W/pilot-report" --read "$P/runs.tar.xz"
python3 -I "$D/call-prices.py" "$A" "$B" "$W/price-report" --read "$T/runs.tar.xz"
diff -r --exclude=runs.tar.xz "$P" "$W/pilot-report"
diff -r --exclude=runs.tar.xz --exclude=repeat.tsv "$T" "$W/price-report"
R="$A/v2/gates/results"
args=()
for name in g45247 p45247
do
  for k in c4000000000 state
  do
    args+=("$name" "$k" "$R/$name/$k.sexp" "$(sha256sum "$R/$name/manifest.json" | cut -c1-64)")
  done
done
(cd "$B/v2" && sbcl --dynamic-space-size 9000 --script "$D/call-prices-check.lisp" "${args[@]}") \
  | cmp - "$T/repeat.tsv"
```

The journal of `m45247` tests a checkpoint at job 80 and a
restart through job 120. The policy check compares it with the
first 120 events of the same seed and version. `path.tsv` contains
one row per proposal per release, so count within a release.
`choices.tsv` records whether a trial saw at least one direct
use. `uses` in the price report counts observed occurrences in
panel answers. Neither is a count of incremental successes.
In `service.tsv` the comparison is against the `base` column.
`paired.tsv` measures the change from the ordinary vote to the
additional trials. For cost per batch use `release` from
`service.tsv`. The within-task `net_saved` omits preparation.

For fresh training use two additional clean restorations,
without extracting any recorded learners there. The two worker
settings below bound parallelism. The initial recordings of 45247
used more parallel arms. Compare deterministic decisions and costs
separately from allocator and clock readings.

```bash
for name in probes callPrices
do
  python3 -I "$D/versions.py" restore "$name" "$W/new-$name" --replica "$W/population"
  python3 -I "$D/unseen-pilot.py" "$W/new-$name" --jobs 2
done
python3 -I "$D/unseen-score.py" "$W/new-probes" --jobs 2 --slots 1
python3 -I "$D/unseen-report.py" "$W/new-probes" "$W/new-pilot-report"
python3 -I "$D/call-prices.py" "$W/new-probes" "$W/new-callPrices" "$W/new-price-report"
diff "$W/new-pilot-report/path.tsv" "$P/path.tsv"
diff "$W/new-price-report/jobs.tsv" "$T/jobs.tsv"
```


## Using the first necessary mismatch

Use the [development and two confirmation draws](#timing-on-additional-validation-questions)
in `G` and `C`. Use the [restored votes](#giving-unused-names-an-individual-vote)
at `A` with all four original states, `W/population` for their
training data and a fresh directory `U`. The following commands check
the proofs against concrete VM substitution, regenerate the two
further validation draws, and reproduce the reports from raw decisions.
The manifest of a draw also covers files which the validation study
never uses.

```bash
S="$D/results/steps"
U="$W/steps"
mkdir "$U"
(cd "$S" && sha256sum --quiet -c SHA256SUMS)
for v in outputSteps clause compulsory
do
  python3 -I "$D/versions.py" restore "$v" "$U/$v" --replica "$W/population"
done
(cd "$U/outputSteps/v2" && sbcl --dynamic-space-size 6500 --script "$D/step-evidence.lisp") \
  | cmp - "$S/steps.tsv"
for v in clause compulsory
do
  (cd "$U/$v/v2" && sbcl --dynamic-space-size 6500 --script "$D/step-predicate.lisp") \
    | cmp - "$S/claims.tsv"
done
J="$U/compulsory"
(cd "$J/v2" && sbcl --dynamic-space-size 6500 --script "$D/callback-check.lisp") \
  | cmp - "$S/callback.txt"
prior=(--exclude 20270201 "$W/population" --exclude 20270301 "$G"
       --exclude 20270412 "$C/draw-20270412" --exclude 20270419 "$C/draw-20270419")
for s in 20270513 20270526
do
  python3 -I "$D/make-functions.py" "$U/$s" "$A/v2/gates/make-x5-tasks.py" \
    --seed "$s" --stream 0 "${prior[@]}" | cmp - "$S/draw-$s.txt"
  cmp "$U/$s/SHA256SUMS" "$S/draw-$s.sha256"
  prior+=(--exclude "$s" "$U/$s")
done
for p in "$G" "$C/draw-20270412" "$C/draw-20270419" "$U/20270513" "$U/20270526"
do
  python3 -I "$D/functions-check.py" "$p" "$J" --validation-only
done | cmp - "$S/replay.tsv"
python3 -I "$D/step-report.py" "$S/length" "$U/table1"
python3 -I "$D/step-report.py" "$S/filter" "$U/table2" --draws dev --modes prefix predicate
python3 -I "$D/step-report.py" "$S/integrated" "$U/table3" --draws fresh --modes ordinary prefix predicate
diff -r "$S/length/out" "$U/table1"
diff -r "$S/filter/out" "$U/table2"
diff -r "$S/integrated/out" "$U/table3"
python3 -I "$D/step-compare.py" "$S" "$G" "$U/20270513" "$U/20270526" "$U/comparison.tsv"
cmp "$U/comparison.tsv" "$S/comparison.tsv"
```

`length` has 20270301 and 20270513, `filter` uses 20270301 and
`integrated` uses 20270526. The comparison asserts identical
controls for every common field of `prefix` before joining the two
development tables. `error_saved` is the net change in search cells
on decisions that end wrong in the later arm, including those that
were already wrong. `teacher` is the top operator of the generating
expression, used only after scoring. `calls` lists active library
names in checked answers only. To inspect an accepted mistake or
an abstention, use `programs.tsv`, which also lists rivals.
The replay asserts that observing the program preserved the
verdict and charge.

To repeat all searches on the original states use the following.
These commands never write into an archived checkpoint.

```bash
python3 -I "$D/step-run.py" "$U/length/dev" "$G" "$U/outputSteps" "$A"
python3 -I "$D/step-run.py" "$U/length/fresh" "$U/20270513" "$U/outputSteps" "$A"
python3 -I "$D/step-run.py" "$U/filter/dev" "$G" "$U/clause" "$A" --modes prefix predicate
python3 -I "$D/step-run.py" "$U/integrated/fresh" "$U/20270526" "$J" "$A" \
  --modes ordinary prefix predicate
for sub in length/dev length/fresh filter/dev integrated/fresh
do
  diff -r "$U/$sub" "$S/$sub"
done
python3 -I "$D/step-inspect.py" "$S/integrated/fresh" "$U/20270526" "$J" "$A" \
  | cmp - "$S/programs.tsv"
```


### Crossing policy boundaries with the same kernel

Repeat one case with a persistent cache. Use `A`, `U` and `J` as
above. The intervention changes the step policy in both directions.
The new build accepts a hit only for repetitions of the same policy.

```bash
E="$D/results/step-key"
(cd "$E" && sha256sum --quiet -c SHA256SUMS)
python3 -I "$D/versions.py" restore stepKeys "$U/stepKeys" --replica "$W/population"
R="$A/v2/gates/results/p50417"
H=$(sha256sum "$R/manifest.json" | cut -c1-64)
for tag in compulsory stepKeys
do
  (cd "$U/$tag/v2" && sbcl --dynamic-space-size 6500 --script "$D/step-memo.lisp" \
     "$U/20270526/validation.sexp" "$R/c10000000000.sexp" "$H") > "$U/$tag.tsv"
done
cmp "$U/compulsory.tsv" "$E/before.tsv"
cmp "$U/stepKeys.tsv" "$E/after.tsv"
```


### Whole releases after the step change

Use `A` with its restored learners and scores from `probes`,
`J` the restored `compulsory` build, and a writable base `W`. Scores
from the earlier [admission pilot](#giving-unused-names-an-individual-vote)
supply the reference entries and prices. Each cold and no-joint row
must agree on every non-timing field after accounting for the
separate rival counters. The omitted sets include dependents.
`prior.tsv` compares a release with the same release before the step
change. `full.tsv` compares each arm with full service under the new
code. `paired.tsv` changes the nomination policy including all
downstream effects. For a one-use cost add `setup` once to `paid`.

```bash
T="$D/results/step-models"
V="$D/results/unseen"
(cd "$T" && sha256sum --quiet -c SHA256SUMS)
python3 -I "$D/step-releases.py" "$A" "$V" "$J" "$T" --read --report "$W/verify-step-models"
diff -r --exclude=raw --exclude=SHA256SUMS "$T" "$W/verify-step-models"
python3 -I "$D/step-releases.py" "$A" "$V" "$J" "$W/new-step-models" --jobs 2
cut -f1-24 "$W/new-step-models/prior.tsv" | cmp - <(cut -f1-24 "$T/prior.tsv")
cut -f1-24 "$W/new-step-models/full.tsv" | cmp - <(cut -f1-24 "$T/full.tsv")
cmp "$W/new-step-models/changes.tsv" "$T/changes.tsv"
```

The original report comparison caught the absence of four cold
arms in the integrated replay. I ran those four with the same flags,
then rechecked all 62, including the original cold controls. The
script now starts with the cold arm for each run.


## Choosing examples from finite teachers

Continue from [the step experiment](#using-the-first-necessary-mismatch).
Use the four restored models in `A`, with `U`, `G` and `C` as there.
The validation draws contain 32 given examples and 200 checks.
`function-oracle.py` reproduces their generation before extending
each problem with 64 disjoint rows. Keep the order of the exclusions.

```bash
T="$D/results/teachers"
Q="$W/teachers"
mkdir "$Q"
(cd "$T" && sha256sum --quiet -c SHA256SUMS)
python3 -I "$D/versions.py" restore survivors "$Q/solver" --replica "$W/population"
python3 -I "$D/make-functions.py" "$U/20270616" "$A/v2/gates/make-x5-tasks.py" \
  --seed 20270616 --stream 0 --exclude 20270201 "$W/population" --exclude 20270301 "$G" \
  --exclude 20270412 "$C/draw-20270412" --exclude 20270419 "$C/draw-20270419" \
  --exclude 20270513 "$U/20270513" --exclude 20270526 "$U/20270526" | cmp - "$T/draw-20270616.txt"
cmp "$U/20270616/SHA256SUMS" "$T/draw-20270616.sha256"
for s in 20270526 20270616
do
  python3 -I "$D/function-oracle.py" "$s" "$U/$s" "$Q/solver" "$Q/$s" | cmp - "$T/oracle-$s.txt"
done
python3 -I "$D/function-query-report.py" "$T/primary" "$T/next" --out "$Q/report"
diff -r "$Q/report" "$T/report"
```

For a complete solver replay, keep one file per model. The three
final conditions keep compatible negative evidence. The `agreed`
condition reconsiders a surviving preference and `variants` also
allows a surviving rival to compete when the preference fails.
The judge replays the final program on all three panels. Its ledger
is separate. To inspect the motivating example alone add
`--names p45247 --start 123 --stop 124` and use a new output path.

```bash
python3 -I "$D/function-query.py" "$Q/primary" "$Q/20270526" "$Q/solver" "$A" --jobs 2
python3 -I "$D/function-query.py" "$Q/next" "$Q/20270616" "$Q/solver" "$A" --jobs 2
diff -r "$T/primary" "$Q/primary"
diff -r "$T/next" "$Q/next"
```


## Closing a branch before storing its edges

Generate `W/population` with [the function generator](#generate-the-challenge-population).
Set `D` to this directory as above. The input lists below use
the same seeds as the development study and two follow-ups.
No dictionary is supplied in this experiment.

```bash
B="$W/branches"
L="$D/results/row-pruning"
mkdir "$B"
(cd "$L" && sha256sum --quiet -c SHA256SUMS)
python3 -I "$D/versions.py" restore rowBranch "$B/late" --replica "$W/population"
python3 -I "$D/versions.py" restore earlyBranches "$B/early" --replica "$W/population"
for x in dev 20270703 20270717
do
  mkdir "$B/$x"
  if test "$x" = dev
  then
    r=20261230
    p=20261232
  else
    r=$x
    p=$((x+1))
  fi
  python3 -I "$D/make-recurrences.py" "$B/$x/recurrences.sexp" --seed "$r"
  python3 -I "$D/make-joint.py" "$B/$x/pairs.sexp" --seed "$p"
done
(cd "$B" && sha256sum --quiet -c "$L/inputs.sha256")
(cd "$B/early/v2" && sbcl --dynamic-space-size 6500 --script "$D/row-proof.lisp") \
  | cmp - "$L/cyclic.txt"
for b in late early
do
  python3 -I "$D/row-report.py" "$L/$b" --proof "$L/$b-proof" --out "$B/$b-table"
  python3 -I "$D/row-report.py" "$L/$b/20270703" "$L/$b/20270717" --out "$B/$b-table/further"
  diff -r "$L/$b-result" "$B/$b-table"
done
python3 -I "$D/row-pruning.py" "$L" "$B/estimate"
diff -r "$L/estimate" "$B/estimate"
```

Use the following to regenerate every solver decision. `plain`
retains the earlier step predicates. `test` applies the general
rejection rule and `ask` also partitions on a missing observation.
The proof scripts include representative substitutions, comparison
with explicit enumeration, negative reuse and interruption. Use
`row-tasks` with `0 1` for a single worker, or residues and a
common stride and restore file order before comparing.

```bash
for b in late early
do
  cd "$B/$b/v2"
  for m in plain test ask
  do
    for t in demand-check joint-check retained-invalidation retained-check
    do
      sbcl --dynamic-space-size 11000 --script "$D/row-policy.lisp" "$m" "$t" seven \
        | cmp - "$L/$b-proof/$t-$m.tsv"
    done
    for x in dev 20270703 20270717
    do
      P="$L/$b"
      if test "$x" != dev; then P="$P/$x"; fi
      for t in recurrences pairs
      do
        sbcl --dynamic-space-size 9500 --script "$D/row-policy.lisp" "$m" row-tasks \
          "$B/$x/$t.sexp" 0 1 5000000 | cmp - "$P/$t-$m.tsv"
      done
    done
  done
done
cd "$B"
```


### Reprice the two sets of finite teachers

Use `Q` and `A` from [choosing examples](#choosing-examples-from-finite-teachers).
`row-questions.py` checks all first-draw records in the independently
run late control against the settled-rival service in the earlier
experiment. The second draw uses that same earlier service directly.
For whole decisions compare the `verdict` field. Programs and rivals
can be present on unsuccessful outcomes too.

```bash
LQ="$D/results/row-teachers"
LB="$D/results/teachers"
(cd "$LQ" && sha256sum --quiet -c SHA256SUMS)
python3 -I "$D/row-questions.py" "$LB" "$LQ/raw" "$B/recheck-teachers"
diff -r "$LQ/tables" "$B/recheck-teachers"
python3 -I "$D/function-query.py" "$B/teachers/20270526/late" "$Q/20270526" "$B/late" "$A" \
  --jobs 1 --methods agreed --rows plain
for x in 20270526 20270616
do
  for p in plain test ask
  do
    python3 -I "$D/function-query.py" "$B/teachers/$x/$p" "$Q/$x" "$B/early" "$A" \
      --jobs 1 --methods agreed --rows "$p"
  done
done
diff -r "$B/teachers" "$LQ/raw"
```


## Carrying classes and reviewing other histories

Keep `B` and `L` from [the row experiment](#closing-a-branch-before-storing-its-edges).
Use `growing` for the change of representation in isolation. `rowReview`
and `growingReview` add the first-disagreement comparison to ordinary
requirements. `reviewPrice` and `growingPrice` also support the
cost-only control. Only `growth-case.lisp` reads out the example
singled out by the development run. No solver uses the number of
that example. The cases end with one extra line checking both programs.

```bash
M="$W/growth"
Z="$D/results/growth"
mkdir "$M"
(cd "$Z" && sha256sum --quiet -c SHA256SUMS)
for v in growing rowReview growingReview reviewPrice growingPrice
do
  python3 -I "$D/versions.py" restore "$v" "$M/$v" --replica "$W/population"
done
(cd "$M/growing/v2" && sbcl --dynamic-space-size 6500 --script "$D/growth-check.lisp") \
  | cmp - "$Z/cycles.txt"
for pair in rowReview/fixed growingReview/increasing
do
  (cd "$M/${pair%/*}/v2" && sbcl --dynamic-space-size 6500 --script "$D/growth-case.lisp" \
    "$B/dev/recurrences.sexp") | cmp - "$Z/case-${pair#*/}.txt"
done
python3 -I "$D/row-report.py" "$Z/dev" --proof "$Z/proof" --out "$M/result"
python3 -I "$D/trace-review.py" "$Z" "$L/late" "$M/comparisons"
python3 -I "$D/trace-oracle.py" "$Z" "$M/answers"
for v in result comparisons answers
do
  diff -r "$M/$v" "$Z/$v"
done
```

For full replay use the reference VM to evaluate all 16 given, 32
oracle and 192 judging rows. The solver receives only the generated
panels. `errors` in the standalone review includes errors of a
withheld fit. Count errors of an **accepted** program only in rows
with verdict `wrong`. The oracle condition checks the complete
teacher and allows at most seven purchased labels.

```bash
python3 -I "$D/row-oracle.py" "$B/dev" "$M/reviewPrice" "$M/teachers" | cmp - "$Z/teachers.txt"
cd "$M/growing/v2"
for m in plain test ask
do
  for t in demand-check joint-check retained-invalidation retained-check
  do
    sbcl --dynamic-space-size 11000 --script "$D/row-policy.lisp" "$m" "$t" seven \
      | cmp - "$Z/proof/$t-$m.tsv"
  done
  for t in recurrences pairs
  do
    sbcl --dynamic-space-size 9500 --script "$D/row-policy.lisp" "$m" row-tasks \
      "$B/dev/$t.sexp" 0 1 5000000 | cmp - "$Z/dev/$t-$m.tsv"
  done
done
for pair in reviewPrice/fixed growingPrice/increasing
do
  cd "$M/${pair%/*}/v2"
  for t in recurrences pairs
  do
    sbcl --dynamic-space-size 9500 --script "$D/trace-review.lisp" \
      "$B/dev/$t.sexp" 5000000 base spent review | cmp - "$Z/${pair#*/}/$t.tsv"
    sbcl --dynamic-space-size 9500 --script "$D/trace-oracle.lisp" \
      "$M/teachers/$t.sexp" 5000000 base spent review | cmp - "$Z/oracle-${pair#*/}/$t.tsv"
  done
done
cd "$M"
```


## Testing unused proposals in a new population

The admission study uses `probedCalls`, the kernel from
the [vote experiment](#giving-unused-names-an-individual-vote)
with the accounting correction, and a new dataset. Here `G` is
the 20270301 position sample and `C` contains the next two draws,
as for the step experiment. Use a new output directory. Prior tasks
are needed only by the generator for exclusion. Restore the X5
driver with the new dataset in the second command group.

```bash
VOTE="$D/results/admission-population"
P2="$W/admission-data"
(cd "$VOTE" && sha256sum --quiet -c SHA256SUMS)
python3 -I "$D/make-functions.py" "$P2" "$A/v2/gates/make-x5-tasks.py" \
  --seed 20270428 --exclude 20270201 "$W/population" --exclude 20270301 "$G" \
  --exclude 20270412 "$C/draw-20270412" --exclude 20270419 "$C/draw-20270419" \
  | cmp - "$VOTE/draw.txt"
cmp "$VOTE/population.txt" "$P2/SHA256SUMS"
python3 -I "$D/functions-check.py" "$P2" "$A" | cmp - "$VOTE/replay.tsv"
```

The same two learning seeds pair all four designs, `g` for the
general dictionary first, `p` with an extra vote for an otherwise
untried placement, and `a` and `b` for the corresponding procedures
with inference of missing function arguments. All use joint calls.
A positive contrast `p − g` counts an increase in the measured
quantity, including for costs and errors. `functions/factorial.tsv`
also includes the service interventions on the same learned states.

```bash
python3 -I "$D/versions.py" restore probedCalls "$W/admission-release" --replica "$P2"
python3 -I "$D/hourly.py" admission "$W/admission-release" "$W/admission-tables" \
  --read "$D/results/admission-x5" --jobs 2
```

For a new learning run, allow ten hours per learner and extra
time for the score workers. To replay a fixed number of jobs replace
`--train` with `--steps N` using a fresh run directory. A wall time
can land on a different job. Keep the original times and mark any
interruption when accounting for the extra process cost.

```bash
python3 -I "$D/versions.py" restore probedCalls "$W/admission-repeat" --replica "$P2"
(
  cd "$W/admission-repeat/v2"
  for seed in 55103 58153
  do
    for v in g p a b
    do
      python3 -I "$D/admission-run.py" "$v" "$seed" --train
      for k in h{01..10} c30000000000 c240000000000
      do
        if test -s "gates/results/$v$seed/$k.sexp"
        then
          python3 -I "$D/admission-run.py" "$v" "$seed" --score "$k" --jobs 2
        fi
      done
    done
  done
)
python3 -I "$D/hourly.py" admission "$W/admission-repeat" "$W/admission-results" --pack --jobs 2
```


## Restoring the integrated three-pass tests

Use `school-data` from the [three-pass curriculum](#three-pass-curriculum).
Confirm that each check rebuilds the active training identity and
all measurement tables from the two checkpoints. The reports mark
all runs as missed. Full third-pass work includes verification.
The test of speed on common checked cases uses search alone.

```bash
E="$W/review-stages"
P="$D/results/three-pass"
(cd "$P" && sha256sum --quiet -c SHA256SUMS)
python3 -I "$D/versions.py" restore integratedSchool "$E" --replica "$W/school-data"
for run in n1877 n6217 f1877 f6217
do
  mkdir "$E/$run"
  tar -xJf "$P/$run.tar.xz" -C "$E/$run"
  python3 -I "$D/curriculum.py" report "$E/$run" --kernel "$E/v2" --integrated "${run:0:1}"
  diff -r "$E/$run/report" "$P/$run"
done
```

To run the learners anew, use the restored tree's unused
`v2/gates/results`. These train until both passes drain. The
solver never receives the scores from the later paired tasks.
Time and memory fields will differ.

```bash
(
  cd "$E/v2"
  for v in n f
  do
    flags=()
    if test "$v" = f; then flags=(--infer-callbacks --open-calls); fi
    for s in 1877 6217
    do
      run="gates/results/$v$s"
      python3 -I gates/x5.py --out "$run" --seed "$s" --staged --heap 12000 \
        --transport --packed --split --admission general-first --acquisition roots \
        --select-inputs "${flags[@]}"
      for stage in pass1 state
      do
        python3 -I "$D/curriculum.py" "$stage" "$run" --kernel . --integrated "$v" --jobs 2
      done
      python3 -I "$D/curriculum.py" report "$run" --kernel . --integrated "$v"
    done
  done
)
```


## Two further draws for bounded rival review

Use the earlier `population` and restored `reviewPrice` under `M`
from [the growth runs](#carrying-classes-and-reviewing-other-histories).
The prior arm has whole steps available but does not replay a failed
Boolean requirement against a changed reply. The three current arms
share that test and suppress edges on rejected root answers.
`spent` discovers alternatives and charges the same work as `review`
before publication, then withholds the new alternatives.

```bash
U="$W/new-rows"
T="$D/results/trace-review"
mkdir "$U"
(cd "$T" && sha256sum --quiet -c SHA256SUMS)
python3 -I "$D/trace-integrate.py" "$T" "$U/recheck"
diff -r "$T/tables" "$U/recheck"
for v in compareRows commonClaims
do
  python3 -I "$D/versions.py" restore "$v" "$U/$v" --replica "$W/population"
done
for s in 20270814 20270828
do
  P="$U/$s"
  mkdir -p "$P/raw"
  python3 -I "$D/make-recurrences.py" "$P/raw/recurrences.sexp" --seed "$s"
  python3 -I "$D/make-joint.py" "$P/raw/pairs.sexp" --seed $((s+1))
  extra=20270821
  if test "$s" = 20270828; then extra=20270904; fi
  python3 -I "$D/row-oracle.py" "$P/raw" "$M/reviewPrice" "$P/teachers" --base "$s" --offset 1 --seed "$extra"
done > "$U/teachers.txt"
cmp "$U/teachers.txt" "$T/teachers.txt"
(cd "$U" && sha256sum --quiet -c "$T/inputs.sha256")
```

The oracle comparison has 32 extra observations per task.
It counts judge errors only on published outcomes. Ordinary review
inspects both retained hypotheses even on ambiguous tasks.

```bash
for s in 20270814 20270828
do
  P="$U/$s"
  for trial in review oracle
  do
    if test "$trial" = review; then data=raw; else data=teachers; fi
    mkdir "$P"/{prior,current,merged}-"$trial"
    for part in recurrences pairs
    do
      task="$P/$data/$part.sexp"
      script="$D/trace-$trial.lisp"
      (cd "$M/reviewPrice/v2" && sbcl --dynamic-space-size 9500 --script "$script" "$task" 5000000 base) \
        > "$P/prior-$trial/$part.tsv"
      (cd "$U/compareRows/v2" && sbcl --dynamic-space-size 9500 --script "$script" "$task" 5000000 base spent review) \
        > "$P/current-$trial/$part.tsv"
      (cd "$U/commonClaims/v2" && sbcl --dynamic-space-size 9500 --script "$script" "$task" 5000000 review) \
        > "$P/merged-$trial/$part.tsv"
      awk -F '\t' 'NR==1 || $3=="review"' "$P/current-$trial/$part.tsv" | cmp - "$P/merged-$trial/$part.tsv"
    done
    for run in prior current; do diff -r "$T/$s/$run-$trial" "$P/$run-$trial"; done
  done
done
python3 -I "$D/trace-integrate.py" "$U" "$U/tables"
diff -r "$T/tables" "$U/tables"
for test in retained-invalidation retained-check joint-check demand-check
do
  (cd "$U/commonClaims/v2" && sbcl --dynamic-space-size 11000 --script "$D/row-policy.lisp" test "$test" seven) \
    | cmp - "$D/results/row-pruning/early-proof/$test-test.tsv"
done
```

The last block also checks the integrated kernel. `row-policy.lisp`
is a wrapper for the archived variants. Its policy binding is
unused by `commonClaims`, which only implements the rejection test.


### Integrated teacher replay and interrupted queries

Use `Q` and `A` from [choosing examples](#choosing-examples-from-finite-teachers),
and `U` from the two further draws. The four frozen learners used
the 10B boundary. The archived runs can be checked without them.

```bash
H="$D/results/merged-teachers"
(cd "$H" && sha256sum --quiet -c SHA256SUMS)
python3 -I "$D/row-questions.py" "$D/results/teachers" "$D/results/row-teachers/raw" \
  "$U/compare-models" --merged "$H/raw"
diff -r "$U/compare-models" "$H/tables"
for s in 20270526 20270616
do
  python3 -I "$D/function-query.py" "$U/models/$s" "$Q/$s" "$U/commonClaims" "$A" --jobs 1 --methods agreed
done
diff -r "$H/raw" "$U/models"
python3 -I "$D/versions.py" restore timedReview "$U/timedReview" --replica "$W/population"
for v in commonClaims timedReview
do
  (cd "$U/$v/v2" && sbcl --script "$D/fuel-review.lisp")
done
```

The first run names 20,000,001 as a rival input twice and then as
a teacher example. The second has no rival on the first probe, a
real disagreement at −3 on the second, two interruptions of the
teacher check and a batch with only the first example.


## Asking a teacher to label a separating input

Use the development inputs under `B/dev` and `M/teachers` from
[the growth comparison](#carrying-classes-and-reviewing-other-histories),
and `U` with the [two new draws](#two-further-draws-for-bounded-rival-review).
The simulator needs a reference program for each problem. The
learner gets an anonymous task with its demonstration and oracle
prefixes. In the sparse study the extra finite control has its
own process, with seven more oracle rows. There is no transfer of
names, queries, examples or state between these invocations.

```bash
E="$W/interactive"
F="$D/results/membership"
S="$D/results/sparse-membership"
mkdir "$E"
python3 -I "$D/versions.py" restore membership "$E/solver" --replica "$W/population"
for x in "$F" "$S"; do (cd "$x" && sha256sum --quiet -c SHA256SUMS); done
(cd "$E/solver/v2" && sbcl --script "$D/member-contracts.lisp") | cmp - "$F/contracts.txt"
python3 -I "$D/member-report.py" report "$F/cases.tsv" "$E/full-tables"
python3 -I "$D/member-report.py" report --sparse "$S/cases.tsv" "$E/sparse-tables"
diff -r "$F/tables" "$E/full-tables"
diff -r "$S/tables" "$E/sparse-tables"
```

For the two additional draws generate the full panels first. The
reference process checks every demonstration and all original
oracle and judging rows against the VM. The jobs below strip the
problem before search. The development and confirmation panels
for the 16-row test use the same procedure.

```bash
for s in 20271002 20271016
do
  P="$E/$s"
  mkdir -p "$P/raw"
  python3 -I "$D/make-recurrences.py" "$P/raw/recurrences.sexp" --seed "$s"
  python3 -I "$D/make-joint.py" "$P/raw/pairs.sexp" --seed $((s+1))
  extra=20271009
  if test "$s" = 20271016; then extra=20271023; fi
  python3 -I "$D/row-oracle.py" "$P/raw" "$E/solver" "$P/teachers" --base "$s" --offset 1 --seed "$extra"
done > "$E/teachers.txt"
cmp "$E/teachers.txt" "$S/teachers.txt"
(cd "$E" && sha256sum --quiet -c "$S/inputs.sha256")
```

Run the solver and label service with a line relay. `input.sexp`
and `expanded.sexp` hold the solver inputs. `reference.sexp`
contains the allowed reference definitions without any example
or judging rows. `channel.sexp` holds all messages sent to the
service. The simulated refusal never crosses the relay, so inspect
`sessions.sexp` for those attempts as well. The separate records
of the first four policies in `original.sexp` on a sparse run
are an intermediate file.

```bash
python3 -I "$D/member-run.py" "$B/dev" "$M/teachers" "$E/solver" "$E/full/dev" --jobs 2
for s in 20270814 20270828
do
  python3 -I "$D/member-run.py" "$U/$s/raw" "$U/$s/teachers" "$E/solver" "$E/full/$s" --jobs 2
done
for s in 20271002 20271016
do
  python3 -I "$D/member-run.py" "$E/$s/raw" "$E/$s/teachers" "$E/solver" "$E/sparse/$s" --jobs 2 --sparse
done
diff -r "$E/full" "$F/raw"
diff -r --exclude=original.sexp "$E/sparse" "$S/raw"
```

To rejudge without rerunning the solvers, use the archived sessions.
The judge checks the messages, labels, charges, acceptance and
exclusions, reconstructs the teachers and generates fresh rows.
For a separate replay of the new runs substitute `$E/full` and
`$E/sparse` for the paths ending in `raw`.

```bash
python3 -I "$D/member-report.py" judge "$F/raw" "$M/teachers" "$U" "$E/solver" "$E/again-full"
python3 -I "$D/member-report.py" judge --sparse "$S/raw" "$M/teachers" "$E" "$E/solver" "$E/again-sparse"
for f in cases.tsv hashes.tsv judge.txt tables
do
  diff -r "$E/again-full/$f" "$F/$f"
  diff -r "$E/again-sparse/$f" "$S/$f"
done
```


The `questions` revision removes the blind probe switch from
the kernel. Replay the directed arm against a fresh service
instance. This takes only the stripped inputs and reference
programs. It compares all 2,720 sessions, including the cost
categories and exact queries and replies. The joint verdict
fails an answer that failed either of the two judges. The
last four columns count correct members of each unresolved
pair on the fresh judge in the finite control.

```bash
python3 -I "$D/versions.py" restore questions "$E/deployed" --replica "$W/population"
python3 -I "$D/member-replay.py" "$E/deployed" "$F/raw" "$S/raw" --jobs 2 > "$E/deployed.tsv"
cmp "$F/deployed.tsv" "$E/deployed.tsv"
python3 -I "$D/member-overlap.py" "$F" "$S" > "$E/overlap.tsv"
cmp "$F/overlap.tsv" "$E/overlap.tsv"
```
### Incomplete review of simpler terms

Keep the two populations and the `questions` restoration from
the preceding section. The [witness](contraction-probe.lisp)
checks both the interrupted comparison in isolation and a later
difference. The last command compares every directed session.

```bash
C="$D/results/contraction"
(cd "$C" && sha256sum --quiet -c SHA256SUMS)
python3 -I "$D/versions.py" restore sameReview "$E/sameReview" --replica "$W/population"
(cd "$E/deployed/v2" && sbcl --script "$D/contraction-probe.lisp") | cmp - "$C/before.txt"
(cd "$E/sameReview/v2" && sbcl --script "$D/contraction-probe.lisp") | cmp - "$C/after.txt"
python3 -I "$D/member-replay.py" "$E/sameReview" "$F/raw" "$S/raw" --jobs 2 > "$E/same-review.tsv"
cmp "$E/same-review.tsv" "$C/replay.tsv"
cmp "$F/deployed.tsv" "$C/replay.tsv"
```

## Decisions on the forced rows

Both builds come from the ordinary function population, though
these checks generate their own observations. No ARC data are
needed for the comparison of the two guard searches. See
[the frozen outputs](results/guard-covers).

```bash
K="$D/results/guard-covers"
(cd "$K" && sha256sum --quiet -c SHA256SUMS)
for g in gateTable gateClasses
do
  python3 -I "$D/versions.py" restore "$g" "$W/$g" --replica "$W/population"
  (cd "$W/$g/v2" && sbcl --script "$D/gate-checks.lisp") | cmp - "$K/checks.txt"
  (cd "$W/$g/v2" && sbcl --script "$D/gate-scale.lisp") > "$W/$g.tsv"
  kind=table
  if test "$g" = gateClasses; then kind=group; fi
  cut -f1-8,11-14 "$W/$g.tsv" > "$W/$g.cells"
  cut -f1-8,11-14 "$K/$kind.tsv" | cmp - "$W/$g.cells"
done
```

Each output gives input rows, unsigned predicates, regime and
number of hits. Compare the totals in columns 7 and 13 **within
each file**. They include setup and a single problem. Bytes
allocated and CPU ticks of these short measurements vary. The
first build transposes the observations. Its direct control
uses the eligible indices and a mask comparison per pair.
The second keeps those indices and memoizes lists of possible
partners. Its direct control constructs the same lists without
memoizing them. The `residue` column for the first build charges
the index. For the second it counts how many lists were built.
Do not subtract these two counters.

### Development diagnostics with no test information

Use the original directory of 400 ARC-AGI-1 training files as
`ARC`. Only the 200 files selected for development are opened.
The comparison checks each against the hash in the earlier
manifest. Reports use the `train` pairs only. Missing counts
are zero. Partitions in the guard reports count each feasible
task once. The `joint` column allows different kinds of tests
in the same conjunction. The search here establishes an upper
bound within these specific candidate languages, without a work
limit or an attempt to disambiguate.

```bash
R="$D/results/position-sets"
(cd "$R" && sha256sum --quiet -c SHA256SUMS)
python3 -I "$D/axes-support.py" "$ARC" | cmp - "$R/support.tsv"
python3 -I "$D/axis-statistics.py" "$ARC" | cmp - "$R/statistics.tsv"
python3 -I "$D/axis-guards.py" "$ARC" | cmp - "$R/guards.tsv"
python3 -I "$D/axis-guards.py" "$ARC" --pairs | cmp - "$R/pairs.tsv"
```
### Programs over sets of positions

See the [derivation and results](position-results.md). Use the
same `$W/population` as for `gateClasses`. The array draws are
independent of this loader input. Generate fresh directories
and compare their digests. The next commands rejudge all program
files with the original build at each stage and regenerate all
tables. The second loop includes two additional draws.

```bash
K="$W/sites"
mkdir "$K"
for tag in fibreMap earlySites wholeDomain
do
  python3 -I "$D/versions.py" restore "$tag" "$K/$tag" --replica "$W/population"
done
A="$K/draws"
for phase in pilot repeat
do
  T="$D/results/position-$phase"
  (cd "$T" && sha256sum --quiet -c SHA256SUMS)
  keys=20271127
  if test "$phase" = repeat; then keys="20271211 20271225"; fi
  for seed in $keys
  do
    python3 -I "$D/make-positions.py" "$seed" "$A/$seed"
  done > "$K/$phase.sha256"
  cmp "$K/$phase.sha256" "$T/generated.sha256"
  python3 -I "$D/position-replay.py" "$A" "$T/raw" "$K" "$K/check-$phase"
  python3 -I "$D/position-report.py" "$A" "$T/raw" "$K/tables-$phase"
  diff -r "$T/tables" "$K/tables-$phase"
done
```

For a fresh search the driver compares both the search records
and the judgments byte for byte. The solver reads `given.sexp`.
Only the verification process receives `judge.sexp`.

```bash
T="$D/results/position-pilot"
for tag in fibreMap earlySites wholeDomain
do
  (cd "$K/$tag/v2" && sbcl --script "$D/section-checks.lisp") | cmp - "$T/section-checks.txt"
done
(cd "$K/earlySites/v2" && sbcl --script "$D/compare-decisions.lisp") | cmp - "$T/compare-decisions.txt"
(cd "$K/wholeDomain/v2" && sbcl --script "$D/input-contracts.lisp") | cmp - "$T/input-contracts.txt"
for phase in pilot repeat
do
  T="$D/results/position-$phase"
  python3 -I "$D/position-replay.py" "$A" "$T/raw" "$K" "$K/search-$phase" --jobs 2 --solve
done
```

### Revisit of the two public ARC training halves

Use `ARC` as above and keep `K` from the preceding array
comparison. All 400 file hashes, code hashes and anonymous
search records are under [position-arc](results/position-arc).
The repository does not need a copy of the official examples
to recompute the tables. To check only the saved observations
omit `--source` and `--replay`. With the data, run the full
checker, including the category counters on changed problems.
The post hoc readback counts mismatched cells in the two new
decisions. It is never imported in a search or validation pass.

```bash
T="$D/results/position-arc"
(cd "$T" && sha256sum --quiet -c SHA256SUMS)
python3 -I "$D/versions.py" restore timedReview "$K/timedReview" --replica "$W/population"
python3 -I "$D/arc-position.py" "$T/raw" "$K/arc-tables" --kernels "$K" \
  --source "$ARC" --replay "$K/arc-check"
diff -r "$T/tables" "$K/arc-tables"
cmp "$T/residuals.tsv" "$K/arc-check/residuals.tsv"
python3 -I "$D/arc-readback.py" "$ARC" | cmp - "$T/interpretation.tsv"
for n in 1 2
do
  python3 -I "$D/axis-guards.py" "$ARC" --minimum "$n" | cmp - "$D/results/position-sets/guards.tsv"
  python3 -I "$D/axis-guards.py" "$ARC" --minimum "$n" --pairs | cmp - "$D/results/position-sets/pairs.tsv"
done
```

To repeat the search, the driver uses each pinned
`gates/arc1.py` in two passes, with only demonstrations in
the first. It checks every column except seconds, CPU and
allocation against the saved result.

```bash
python3 -I "$D/arc-position.py" "$T/raw" "$K/arc-full-tables" --kernels "$K" \
  --source "$ARC" --replay "$K/arc-full" --solve --jobs 2
diff -r "$T/tables" "$K/arc-full-tables"
cmp "$T/residuals.tsv" "$K/arc-full/residuals.tsv"
```

## Sharing a failed comparison on the same releases

Use the same `A` and `V` as in [the 62 evaluations](#whole-releases-after-the-step-change),
including the trained states and complete original rows. Here
`--previous` chooses an intervening solver as the baseline.
The change to ordinary calls can also affect the cold and
no-joint arms. The driver checks identical inputs, costs of
restoration and active names, and requires no joint-call
accounting in those controls. It records changes in their
outcomes. The stronger equality check in the earlier experiment
continues to apply without `--previous`.

```bash
V="$D/results/unseen"
T="$D/results/merged-releases"
P="$D/results/step-models"
J="$W/merged"
python3 -I "$D/versions.py" restore commonClaims "$J" --replica "$W/population"
(cd "$T" && sha256sum --quiet -c SHA256SUMS)
python3 -I "$D/step-releases.py" "$A" "$V" "$J" "$T" --read --report "$W/verify-merged" --previous "$P"
diff -r --exclude=raw --exclude=SHA256SUMS "$T" "$W/verify-merged"
python3 -I "$D/step-releases.py" "$A" "$V" "$J" "$W/new-merged" --jobs 2 --previous "$P"
for f in prior full
do
  cut -f1-24 "$W/new-merged/$f.tsv" | cmp - <(cut -f1-24 "$T/$f.tsv")
done
cmp "$W/new-merged/changes.tsv" "$T/changes.tsv"
```

## Signs, decisions and library roles

Start from [the eight restored learners](#restore-the-eight-scored-learners).
Use a fresh `K`. The paired task records and decisions can also
be checked without running SBCL again.

```bash
T="$D/results/scope-evidence"
P="$D/results/scope-deployment"
R="$D/results/role-review"
X="$W/functions-release/v2/gates/results"
K="$W/guards"
for f in "$T" "$P" "$R"
do
  (cd "$f" && sha256sum -c --quiet SHA256SUMS)
done
mkdir "$K"
python3 -I "$D/scope-data.py" "$T" "$K/sign-summary" --panels "$P/raw"
diff -r "$T/tables" "$K/sign-summary"
python3 -I "$D/scope-results.py" "$P/raw" "$K/prices"
diff -r "$P/tables" "$K/prices"
python3 -I "$D/role-check.py" "$R" "$K/check.tsv" --prior "$P/raw"
cmp "$K/check.tsv" "$R/role-test.tsv"
```

Here `original` is the training kernel, `current` the one used
for the paired fits. Each receives exactly the same dictionary.
The evidence script discards the stored omission cache first.
Its vocabulary is built from the dictionary and the original
seed. The dedicated validation panels are part of the replica.

```bash
for pin in wholeDomain scopeCases lawRoles
do
  python3 -I "$D/versions.py" restore "$pin" "$K/$pin" --replica "$W/population"
done
mkdir -p "$K"/signs
for run in n31981 o31981 l31981 f31981 n36913 o36913 l36913 f36913
do
  mkdir -p "$K/signs/$run"
  for pass in original current
  do
    src="$W/functions-release"
    if [ "$pass" = current ]
    then
      src="$K/wholeDomain"
    fi
    prefix="$K/signs/$run/$pass"
    (cd "$src/v2" && sbcl --dynamic-space-size 7200 --script "$D/guard-signs.lisp" \
      "$X/$run/h02.sexp" "${run:0:1}" "$prefix.tsv" > "$prefix.log")
    for suffix in log tsv
    do
      cmp "$prefix.$suffix" "$T/$run/$pass.$suffix"
    done
  done
done
```

The `scopeCases` pin holds the experimental compiler. The checks
include an independent enumeration of signed tests, fitted
models, screens and all later task fields except runtime,
allocation and preparation times. Use a fresh directory for each
execution. `role-check.py` issues a separate pair of service
runs using the original training states.

```bash
(cd "$K/scopeCases/v2" && sbcl --script "$D/scope-checks.lisp") | cmp - "$T/compiler.txt"
for stage in learn score
do
  python3 -I "$D/scope-fit.py" "$stage" "$K/scopeCases/v2" "$X" "$K/raw" --jobs 3
done
python3 -I "$D/scope-results.py" "$K/raw" "$K/new-prices" --replay "$P/raw"
diff -r "$P/tables" "$K/new-prices"
(cd "$K/wholeDomain/v2" && sbcl --script "$D/law-permissions.lisp") | cmp - "$R/lawRolebefore.log"
(cd "$K/lawRoles/v2" && sbcl --script "$D/law-permissions.lisp") | cmp - "$R/lawRoleafter.log"
python3 -I "$D/role-check.py" "$K/roles" "$K/new-roles.tsv" --prior "$P/raw" \
  --reference "$R" --kernels "$K" --releases "$X" --jobs 4
cmp "$K/new-roles.tsv" "$R/role-test.tsv"
```


## Learned equations on tasks with missing functions

Use the generated `$W/population` from
[the harder X5 run](#restore-the-eight-scored-learners).
This supplies the rest of the pinned input tree. X6 loads its
usual discovery data. The later questions are separate.

* `openSides` is the first version. Explicit control contexts
  remained active on fallback.
* `directCalls` screened direct application by type after
  reserving a second pass. It did not recover the lost answer.
* `liveSides` does the screen before reserving, and removes all
  suggested contexts in the reserve. This is the main comparison.

The client loads the ordinary X6 acquisition and the same typed-bank
sampling procedures used by `--depth`. The load flag suppresses
only the CLI. All learning runs except the primitive control must
satisfy the ordinary X6 gate. One command supplies demonstrations,
the other reopens the emitted library, reads the programs and
checks the answers. The driver records kernel, data and client
digests. The following also re-creates the populations and
rechecks every returned program in the saved runs.

```bash
L="$W/latent"
mkdir "$L"
for pin in openSides directCalls liveSides
do
  python3 -I "$D/versions.py" restore "$pin" "$L/$pin" --replica "$W/population"
done
K="$L/liveSides/v2"
python3 -I "$D/make-latent.py" "$K" "$L/pilot" 20270429 --n 4
python3 -I "$D/make-latent.py" "$K" "$L/first" 20270501 --n 16 --exclude "$L/pilot"
python3 -I "$D/make-latent.py" "$K" "$L/second" 20270502 --n 16 --exclude "$L/pilot" "$L/first"
for pin in openSides liveSides
do
  T="$D/results/latent"
  if [ "$pin" = openSides ]
  then
    T="$D/results/latent-early"
  fi
  (cd "$T" && sha256sum -c --quiet SHA256SUMS)
  python3 -I "$D/latent-report.py" "$T" "$L/tables-$pin"
  diff -r "$T/tables" "$L/tables-$pin"
  for set in pilot first second
  do
    case "$set" in
      pilot) draw=1811 ;;
      first) draw=1847 ;;
      second) draw=1891 ;;
    esac
    diff -r "$T/$set/data" "$L/$set"
    python3 -I "$D/latent.py" "$L/$pin/v2" "$L/$set" "$L/check-$pin-$set" \
      --draw "$draw" --judge "$T/$set/raw" --jobs 2
  done
done
python3 -I "$D/latent.py" "$L/directCalls/v2" "$L/first" "$L/check-direct" \
  --draw 1847 --arms passive short --judge "$D/results/latent-early/direct"
```

Repeat the loop with `--reference` in place of `--judge`
and a fresh output directory for a full solve and comparison.
That option requires every column except CPU time to agree.
Compare the actual named dictionary and nominated terms too.
The short and nearest-size controls use the same contexts in
their respective named and inline arms. `setup.tsv` includes
discovery costs printed by the ordinary gate, sampled sizes,
selection and diagnostic work, and the extra lengths of
definitions. In `arms.tsv`, `started` counts attempts to open
an inline plan, `offered` counts held candidates, and `direct`
counts checked answers whose program was held from a root
context. `named` counts checked answers mentioning at least
one new name. `repeat` pools only the two 96-task draws.
`changes.tsv` includes verdict changes and different programs
with the same verdict. In each contrast, `saved` is reference
minus intervention, over all tasks. `shared` restricts that
difference to common checked answers.


## Does a general equation survive deployment?

Use the two restores in
[learned equations](#learned-equations-on-tasks-with-missing-functions)
and the committed prefixes in
[the harder stream](#restore-the-eight-scored-learners).
For each solver, the standard score uses joint calls on all
models. The second client runs the same score twice, optionally
making the visible shorter sides from the journal available.
It checks each state and reads only the committed prefix of
its journal. No atomicity is assumed for later steps.
The comparisons read all eight states, also those with no
eligible proposal. The files under `prior` are the earlier
joint scores, one per state.

```bash
L="$W/latent"
R="$W/functions-release/v2/gates/results"
P="$D/results/lift-releases"
(cd "$P" && sha256sum -c --quiet SHA256SUMS)
for run in early current
do
  case "$run" in
    early) K="$L/openSides/v2" ;;
    current) K="$L/liveSides/v2" ;;
  esac
  T="$P/$run"
  python3 -I "$D/lift-held.py" "$T/raw" "$L/bill-$run.tsv"
  python3 -I "$D/lift-current.py" "$T/standard" "$P/prior" "$L/check-$run.tsv" --compare "$T/raw"
  cmp "$L/bill-$run.tsv" "$T/prices.tsv"
  cmp "$L/check-$run.tsv" "$T/changes.tsv"
  # To solve the panel from scratch
  S="$L/serve-$run"
  python3 -I "$D/lift-held.py" "$S/raw" "$S/prices.tsv" --kernel "$K" --states "$R"
  python3 -I "$D/lift-current.py" "$S/standard" "$R" "$S/changes.tsv" \
    --kernel "$K" --releases "$R" --compare "$T/raw" "$S/raw"
  cmp "$S/prices.tsv" "$T/prices.tsv"
  cmp "$S/changes.tsv" "$T/changes.tsv"
  diff -r "$S/raw" "$T/raw"
done
```


## What must an unknown body return?

The [article](open-contexts.md#what-must-an-unknown-body-return)
describes these measurements. Retain `$W/population` and
`$W/functions-release` from the [harder stream](#restore-the-eight-scored-learners).
The earlier two X6 panels are under `results/latent`.
The third uses the same generator and excludes those panels and
the pilot. `requiredAnswers` is the source of the original
measurements. The proof, trace, answers and judge are separate.
The `--reference` comparisons ignore CPU time but require the
same programs, work, judgments and proof counters.

```bash
B="$W/required"
mkdir "$B"
T="$D/results/latent"
P="$D/results/required"
S="$D/results/required-stress"
R="$W/functions-release/v2/gates/results"
python3 -I "$D/versions.py" restore requiredAnswers "$B/solver" --replica "$W/population"
K="$B/solver/v2"
(cd "$P" && sha256sum -c --quiet SHA256SUMS)
(cd "$S" && sha256sum -c --quiet SHA256SUMS)
python3 -I "$D/required-report.py" "$P" "$B/tables"
diff -r "$P/tables" "$B/tables"
(cd "$K" && sbcl --script "$D/required-check.lisp") > "$B/coverage.tsv"
cmp "$P/coverage.tsv" "$B/coverage.tsv"
python3 -I "$D/make-latent.py" "$K" "$B/third/data" 20270504 --n 16 \
  --exclude "$T/pilot/data" "$T/first/data" "$T/second/data"
diff -r "$P/third/data" "$B/third/data"
python3 -I "$D/latent.py" "$K" "$B/third/data" "$B/third/raw" \
  --arms calls short both --draw 1907 --reference "$P/third/raw"
python3 -I "$D/required-run.py" "$K" "$T" "$B/raw" --reference "$P/raw"
python3 -I "$D/required-run.py" "$K" "$B" "$B/raw" --series third --reference "$P/raw"
python3 -I "$D/required-held.py" "$K" "$R" "$D/results/lift-releases/current/standard" \
  "$B/held" --reference "$P/held"
python3 -I "$D/required-report.py" "$B" "$B/fresh"
diff -r "$P/tables" "$B/fresh"
```

The additional questions are used only to judge saved answers.
Use the original records for a short check or pass `--artifacts "$B"`
to `required-stress.py` to check the fresh ones. This reads the
third panel under `third/data` too.

```bash
python3 -I "$D/required-stress.py" "$K" "$R" "$W/population" "$B/box"
python3 -I "$D/required-stress-report.py" "$B/box" "$B/box/tables"
diff -r -x SHA256SUMS "$S" "$B/box"
```


## From a general equation to an admitted definition

This study crosses the use of necessary answers with the nomination
of general expressions. See the [protocol](protocol.md#learning-with-necessary-observations-and-general-contexts)
and its [accounting amendment](protocol.md#cost-of-a-failed-subsequence-test).
The `contextPilot` pilot ran on the first harder stream `$W/population`,
built [here](#restore-the-eight-scored-learners). It used a six-case
panel, 150k trials and two copies of a 710-job training sequence.
The kernel with a single restart had to agree with uninterrupted
training on all job and state fields except time and allocator
statistics. The run then scored 12 validation cases with 14
settings, including all six omissions. Its raw data contain
the complete journal and both checksummed checkpoints. The replay
compares the results of the two runs and also allows comparison
to the saved digests.

```bash
E="$W/context-pilot"
P="$D/results/context-pilot"
mkdir "$E"
(cd "$P" && sha256sum -c --quiet SHA256SUMS)
for job in read run
do
  python3 -I "$D/versions.py" restore contextPilot "$E/$job" --replica "$W/population"
  if [ "$job" = read ]
  then
    python3 -I "$D/context-pilot.py" "$E/$job/v2" "$E/$job-report" --read "$P/pilot.tar.xz"
  else
    python3 -I "$D/context-pilot.py" "$E/$job/v2" "$E/$job-report" --run
  fi
  cmp "$P/restart.tsv" "$E/$job-report/restart.tsv"
  cmp "$P/service.tsv" "$E/$job-report/service.tsv"
done
```

For the full comparison use the new population and `consequencePaid`.
The first command rebuilds the other seven earlier populations in a
temporary directory to verify exclusions in the final draw.
No learner needs access to them. The second restore compares all
input bytes to the pin. Replay the independent teachers
in the VM, then recover every historical run and rederive the tables
without running any synthesis.

```bash
Q="$D/results/consequence-population"
X="$W/consequence-data"
F="$W/consequence-release"
(cd "$Q" && sha256sum -c --quiet SHA256SUMS)
python3 -I "$D/consequence-data.py" "$E/read/v2" "$W/population" "$X"
python3 -I "$D/versions.py" restore consequencePaid "$F" --replica "$X"
python3 -I "$D/functions-check.py" "$X" "$F" > "$W/consequence-vm.tsv"
cmp "$Q/replay.tsv" "$W/consequence-vm.tsv"
OPENBLAS_NUM_THREADS=1 python3 -I "$D/hourly.py" consequence "$F" "$W/consequence-tables" \
  --read "$D/results/consequence-x5" --jobs 2
```

Use a separate restore for new training. The design letters are
`d` for the common model, `r` to add the first required answer,
`c` to nominate definitions and `b` to use both. All four
learn arguments from previously acquired instances, try joint
calls and probe otherwise untried placements. The loop below
shows one run at a time. The recorded study ran the eight
learners concurrently. For replay by job count use `--steps N`
with the number from a training receipt. The wall-clock states
will change. Scoring reads a committed prefix and can run
concurrently with training once a release exists.

```bash
F="$W/consequence-new"
python3 -I "$D/versions.py" restore consequencePaid "$F" --replica "$X"
(
  cd "$F/v2"
  for seed in 63587 64231
  do
    for v in d r c b
    do
      python3 -I "$D/consequence.py" "$v" "$seed" --train
      for k in h{01..10} c30000000000 c240000000000
      do
        if [ -s "gates/results/$v$seed/$k.sexp" ]
        then
          python3 -I "$D/consequence.py" "$v" "$seed" --score "$k" --jobs 2
        fi
      done
    done
  done
)
OPENBLAS_NUM_THREADS=1 python3 -I "$D/hourly.py" consequence "$F" "$W/consequence-new-tables" --jobs 2 --pack
```

The `consequences` tables separate birth, nomination, trial,
admission and use. `training-proof.tsv` and `service-proof.tsv`
record **subsets** of joint-call work. In `factorial.tsv`
`full` runs the service that the model learned with. `lazy`
and `asked` give every model the same test-time solver with
the proof off or on. `off` disables joint calls. The frozen
`no-contexts` scores remove new context names and their
callers. The measurements in `paired.tsv` include the
within-model effects `require` and `contexts` and the
between-model comparisons for the two learning decisions.


## Can an answer determine the next question?

The [study](open-contexts.md#when-a-reply-determines-the-next-question)
uses the same eight releases at hour two as the earlier necessary
answer study. Follow [restore the eight scored learners](#restore-the-eight-scored-learners)
first. Keep the assignments for `D` and `W` from that section.
Use a different empty output location for each invocation.

```bash
(cd "$D/results/dependent" && sha256sum --quiet -c SHA256SUMS)
python3 -I "$D/dependent-replay.py" "$W/answer-check" "$W/functions-release"
```

The default verification restores the four sources, repeats the
finite reference enumeration including the minimum prices, rebuilds
the new teachers, extracts both saved service archives and checks
the paired summaries. It also executes the returned programs on
the original and additional inputs. To include every synthesis call
as well, use the following longer command.

```bash
python3 -I "$D/dependent-replay.py" "$W/answer-fresh" "$W/functions-release" --service --jobs 3
```

The result folders in the service archive correspond to the
sources `cost` (`answerPrice`), `dependent` (`dependent`),
`continued` (`answerTail`) and `computed` (`computedTail`).
The reserved comparison uses only `answerTail`. Individual
`proof.tsv` files contain the conditional counters in the columns
beginning `d-`. `conditional-report.py` compares the historical
and corrected charges in `account-*`, the first question and
reconstruction in `conditional`, and reconstruction and retention
in `continued`. `overall` compares the first question with retention.
`expressions` adds primitive computations. In the separate
`stress/paired.tsv` and `new-stress/paired.tsv` tables each method
is compared directly with the first question. `dense` counts
programs surviving all checks. Each aggregate marked `all` already
includes the preceding individual draws or deployments.


## Learning syntax and paying for it on a deployed dictionary

See [the report](learned-grammars.md) and
[the planned comparisons and revisions](protocol.md#a-grammar-after-a-failed-composition-search).
Keep `D` at this directory and `W` at a fresh writable workspace,
both absolute. The fast path reads the signed observations, including
actual code strings, prices, stress checks and source covers. It
requires no running learner.

```bash
B="$D/results/productions"
(cd "$B" && sha256sum --quiet -c SHA256SUMS)
python3 -I "$D/productions-report.py" "$B/raw" "$W/grammar-pilot"
diff -r "$B/tables" "$W/grammar-pilot"
python3 -I "$D/production-replay.py" "$W/grammar-replay"
```

`production-replay.py` first checks the archive digest. Unpacked
raw rows appear in `grammar-replay/record`. Each `tasks.tsv` has a
sibling `read.txt` with the setup charge, number of solution
instances seen and number then available. The early controls have
the same current executable dictionary as the others. The shorter
syntax history is the only difference. The two cap failures appear
under `old`. For the reported comparisons `syntax` has a shared
limit, `correct` also fixes alpha conversion and `prepared` adds
precompilation. The panels include every evaluated method, even
when it could have been rejected early. In `trials/choices.tsv`
`both_panels` adds the unshortened validation bills for the
incumbent and candidate. The column `net` covers service after one
installation of each selected model. It excludes validation and
all earlier training.

For full reconstruction first perform the `--read` steps for
[the crossed run](#the-final-crossed-study)
and [the original function trial](#functions-as-learned-arguments).
The needed trees are `crossRoot` at `$W/cross` and `quotientCalls`
at `$W/functions-release` with their journals and checkpoints.
The comparison needs hours one and eight for functions and one and
ten for the crossed pilot. Use a fresh destination for each command.

```bash
python3 -I "$D/versions.py" restore answerTail "$W/grammar-base" --replica "$W/population"
python3 -I "$D/productions-report.py" "$W/grammar-data" "$W/grammar-results" \
  --experimental "$W/grammar-base" --functions "$W/functions-release" \
  --cross "$W/cross" --reference "$B/raw"
python3 -I "$D/production-replay.py" "$W/grammar-again" \
  --functions "$W/functions-release" --jobs 2
```

The latter restores and checks the five implementations, runs
the ordinary solver and all grammar comparisons, verifies
the expected duplicate-closure failure, and reruns the
corrected minima, stress probes, validation and origin
analysis. It compares deterministic rows with the saved
observations. Timings and allocations are measured anew.
Production setup is charged to each release. Enumerating
possible sources after the fact is analysis work only.


## Ground compositions of higher-order tasks inside X5

[The protocol](protocol.md#learning-the-grammar-inside-x5-on-higher-order-compositions)
fixes the population, arms and costs. The generator rebuilds exclusion
sets from the earlier studies. Its output includes the hidden recipes.
The agenda sees only its X5 cases. The two scoring distributions
are paired by recipe. All 1,063,680 new labels are cross-checked
with Lisp, including those never supplied to training.

```bash
P=$W/specialized-population
Q=$D/results/specialized-population
python3 -I "$D/make-specialized.py" v2 "$P" --rebuild
python3 -I "$D/versions.py" restore syntaxLoop "$W/specialized" --replica "$P"
python3 -I "$D/make-specialized.py" "$W/specialized/v2" "$P" --verify | cmp - "$Q/replay.tsv"
(cd "$P" && sha256sum --quiet -c SHA256SUMS)
```

To repeat training, use a fresh tree. Each invocation with
`--train` takes ten agenda hours. The original orders can be run
concurrently given enough memory. `--steps N` in a fresh learner
instead stops at job N. For an exact prefix repeat use the cumulative
job count at the desired boundary and score `state` directly with
the arguments from [specialized.py](specialized.py). Checkpoint
times depend on the machine and other activity.

```bash
python3 -I "$D/versions.py" restore syntaxLoop "$W/specialized-repeat" --replica "$P"
(
  cd "$W/specialized-repeat/v2"
  for seed in 71317 74729; do
    for variant in s d g b; do
      python3 -I "$D/specialized.py" "$variant" "$seed" --train
      for key in h{01..10} c30000000000 c240000000000; do
        if test -s "gates/results/$variant$seed/$key.sexp"; then
          python3 -I "$D/specialized.py" "$variant" "$seed" --score "$key" --jobs 2
        fi
      done
    done
  done
)
python3 -I "$D/hourly.py" specialized "$W/specialized-repeat" "$W/specialized-repeat-results" --pack --jobs 2
```

[The decision check](syntax-votes.py) follows the order of testing
the incumbent's cases. Unmeasured cells require a witnessed loss in
that stage or rejection on the first panel. It checks both demands
for improvement, every grammar replacement and the changes of
dictionary that clear a release. A withdrawal tried inside another
job shares that job's charge. `guidance.tsv` lists all such votes,
`installs.tsv` their cumulative effect on release, and the two
`*-proof.tsv` files show the work performed inside search.
`g_offered` counts proposals. The solver can return another answer
or retain a residual fit. The paired removal is the measure of the
effect on actual service.

## The path, first use and pooled return of a function

First restore [the original function study](#restore-the-eight-scored-learners)
with `hourly.py integrated --read`. Use the commands below after
this step. The intermediate omissions have their own scored
observations because the original hourly run included omissions
only at the two endpoints.

```bash
T=$W/functions-release
U=$W/function-tables
B=$D/results/functions-x5
V=$W/functions-extra
mkdir -p "$V"
python3 -I "$D/pooled.py" "$T" "$U/functions" "$V/pooled"
python3 -I "$D/hourly-overview.py" "$U" "$V/overview"
python3 -I "$D/release-path.py" "$T" "$U" "$V/path"
for sub in pooled overview path; do
  (cd "$V/$sub" && sha256sum --quiet -c "$B/$sub/SHA256SUMS")
done
(cd "$B/first-use" && sha256sum --quiet -c SHA256SUMS)
python3 -I "$D/first-uses.py" "$T" "$U/functions" "$B/first-use/observations" "$V/first" --read
diff -r "$B/first-use/tables" "$V/first"
```

For a fresh intervention omit `--read` and use a fresh directory
in place of `"$B/first-use/observations"`. Each first use is the
first *hourly release* on which an inferred operation is active.
The omission takes all its callers with it. The `direct` subset
contains answers using the omitted name in the returned syntax.
`through` requires another removed name and no direct occurrence.
`neither` covers all remaining cases. `outside` combines the last
two. These subsets are defined using answers in the full service
even when those answers were rejected at review.

[The joint resampling](pooled.py) pairs each comparison on its
original tasks. It applies a single set of 10,000 multinomial
draws to all the same recipes, grouping both input distributions
and all orders and models in a contrast. Use `study.tsv` for
totals and 2.5th and 97.5th percentiles, `order.tsv` to separate
the orders, and `decisions.tsv` for the contributions of individual
questions. Changes in checked and wrong counts are after minus
before. Savings are before minus after, including verification.
`common_saved` restricts the same sum to cases checked in both
arms. `common_search_saved` excludes verification. `investment`
is additional training, restore and any recorded rework. The
intervals in these tables cover service only. `library-growth`
uses the same before and after states as `growth` with guidance
disabled on both sides.
### Rebuild the equation counts from every hourly prefix

The reader uses the version of the analysis in
[the earlier experiment](#does-a-general-equation-survive-deployment).
`T` above contains all checkpoints, restored by `hourly.py`.
The output file must be new.

```bash
python3 -I "$D/versions.py" restore openSides "$V/reader" --replica "$W/population"
(
  cd "$V/reader/v2"
  sbcl --dynamic-space-size 6500 --script "$D/lift-incidence.lisp" \
    "$T/v2/gates/results/" "$V/lifts.tsv" 10 \
    n31981 o31981 l31981 f31981 n36913 o36913 l36913 f36913
)
cmp "$V/lifts.tsv" "$B/incidence/lifts.tsv"
```

Each row is cumulative. `pairs` counts general equations from
all earlier lift jobs including repetitions. `unique` counts
distinct records. The four views beginning at `archive`, `any`,
`general` and `acquisition` each give the number of usable pairs,
distinct shorter sides of such pairs, compatible distinct sides,
shorter sides visible independently of the other side, names in
the scope and names with function parameters.

### Function literals and private dependencies

Use the `specialized-population` directory built above. These small
tests need no learner results. The replica only verifies the exact
version of the kernel and its inputs.

```bash
P=$W/specialized-population
C=$D/results/contracts
python3 -I "$D/versions.py" restore historyReview "$W/names-old" --replica "$P"
python3 -I "$D/versions.py" restore namedLiterals "$W/names-new" --replica "$P"
(cd "$W/names-old/v2" && sbcl --script "$D/named-function.lisp") | cmp - "$C/named-before.txt"
(cd "$W/names-new/v2" && sbcl --script "$D/named-function.lisp") | cmp - "$C/named-after.txt"
(cd "$W/names-new/v2" && sbcl --script "$D/interface-lattice.lisp") | cmp - "$C/interfaces.txt"
```

`hiddenRevised` is the intervening version with private definitions
and the original treatment of function literals. Restoring it requires
the same replica. [The five unit tests](../../v2/tests/interface.lisp)
also cover cached productions, staged validation, the memo and guards.
The graph check compares declarations with an independent calculation
from explicit parent lists before and after each revocation.

## Removing access without revoking a definition

Restore [the original eight function learners](#restore-the-eight-scored-learners)
and their population first. The `hiddenQuotient` receiver
adds private dependencies and a scoring control to the earlier
`quotientCalls` revision. This keeps the earlier route choices
and evidence treatment. These archived programs use no named function literals.
See [the later literal repair](#function-literals-and-private-dependencies)
for that boundary in the current kernel.

```bash
S=$W/functions-release
K=$W/hiddenQuotient
R=$D/results/interfaces
A=$W/visibility
python3 -I "$D/versions.py" restore hiddenQuotient "$K" --replica "$W/population"
(cd "$R" && sha256sum --quiet -c SHA256SUMS)
mkdir "$A"
tar -xJf "$R/observations.tar.xz" -C "$A"
python3 -I "$D/interfaces.py" "$S" "$K" "$A" --read
python3 -I "$D/interface-report.py" "$S" "$K" "$A" "$W/visibility-tables"
diff -r "$R/tables" "$W/visibility-tables"
python3 -I "$D/interface-strata.py" "$S" "$W/visibility-tables" "$W/visibility.tsv"
cmp "$R/strata.tsv" "$W/visibility.tsv"
```

The [observations](results/interfaces) contain 16 unchanged
controls, 50 single changes and eleven extra joint ones.
A release with a single dependency uses its single observation
for both measurements. A release with no dependencies uses its
unchanged control. The ordinary omission with removal of callers
is in the original function study. In `comparisons.tsv`, `total`
restores the entire omitted set, `caller` restores that set with
a private helper, `private` changes usual to internal use, and
`joint` makes the same change for every helper at once. A
blank occurrence count in the comparison table means zero. `net` subtracts changes to
setup. In `strata.tsv`, `composed-hof` is a role visible before
service. `occurred` and `absent` describe the scored answers,
so they are unsuitable as selectors. Regenerate all observations
with the same check of returned terms, charges and verdicts.
The repeat ignores elapsed and CPU times and allocated bytes.

```bash
python3 -I "$D/interfaces.py" "$S" "$K" "$W/visibility-new" --reference "$A" --jobs 2
```

## Shares of the dictionary by origin

The per-run `h01-dictionary.tsv`, `h10-dictionary.tsv` and
`provenance.tsv` are outputs of [the X5 verifier](x5-reports.py).
[The encoder](dictionary.lisp) decodes each body before
registering it for use in the next. It attributes the entry
to the first job that expanded the archive, even if several
solutions later use that name. The following comparison needs
only the published tables. The full studies reproduce them
from their own journals, checkpoints and scored job traces.

```bash
B=$D/results/origins/first
python3 -I "$D/origins.py" "$D/results" "$W/origins" x5 replica cross trace-x5 functions-x5
(cd "$W/origins" && sha256sum --quiet -c "$B/SHA256SUMS")
```

`inputs.tsv` gives a digest for each source. `learners.tsv`
and `studies.tsv` cover four different views. `deployed`
is the union of `general` and `witness`. `archive` includes
all candidates. Each view gets its own code. The function
bit counts include a signature and an extension bit. The
`_body` variants exclude both. The `plain`, `routes`,
`independent` and `direct` columns correspond to the four
percentages in [the report](compounding.md#how-many-bits-came-from-generic-search).
`composition` extends only `plain` by witness search with at
least one prior dependency, all from the same recursively
defined group. `label` counts the entry tag alone. Group by
the winning route for a solve and by job otherwise in
`routes.tsv`. An ancestry test concerns dependencies of
the returned program. It cannot reconstruct the proposals
that search discarded.

### Restore the specialized releases

After generating [the population](#ground-compositions-of-higher-order-tasks-inside-x5),
use the fresh restores below for the eight original agendas
and the four pairs testing the backward bound. The original
trial uses the full set of profiles. The next two use `s` and
`b` only, changing the consumer with the same training settings.
`hourly.py` restores training and scores, checks each journal and
the individual receipts, and rebuilds the published tables. It
also collects earlier crossings of work thresholds when a single
learner has them. A paired contrast requires both endpoints.

```bash
export OPENBLAS_NUM_THREADS=1
P=$W/specialized-population
for side in specialized before after; do
  case "$side" in
    specialized) tag=syntaxLoop; label=specialized; archive=specialized-x5 ;;
    before) tag=namedLiterals; label=outside; archive=outside-before ;;
    after) tag=typeOutside; label=outside; archive=outside-after ;;
  esac
  K=$W/$side-release
  python3 -I "$D/versions.py" restore "$tag" "$K" --replica "$P"
  python3 -I "$D/hourly.py" "$label" "$K" "$W/$side-tables" --jobs 2 --read "$D/results/$archive"
done
```

To generate independent learners for `before` and `after`,
repeat the `specialized-repeat` commands with fresh destinations
and the corresponding tags. Use `s b` in the inner training loop,
`--train --heap 12000` and `hourly.py outside`. Keep the scoring
commands unchanged.

## When can a type still reach the requested result?

[The design and test](protocol.md#which-productions-can-still-contribute-to-the-requested-output)
separate an observer, a finite grammar, a standalone packed bank
and the entire solver. Restore [the function releases](#restore-the-eight-scored-learners)
and [the specialized releases](#restore-the-specialized-releases)
first. Use the same population as the specialized learners when
restoring the two consumers. The scripts check source and input hashes.

```bash
R=$W/functions-release
S=$W/specialized-release
T=$D/results/type-context
X=$W/types
A=$X/read
mkdir -p "$A"
for tag in namedLiterals typeOutside; do
  python3 -I "$D/versions.py" restore "$tag" "$X/$tag" --replica "$W/specialized-population"
done
(cd "$T" && sha256sum --quiet -c SHA256SUMS)
tar -xJf "$T/observations.tar.xz" -C "$A"
python3 -I "$D/type-context.py" "$R" "$S" "$X/namedLiterals" "$X/table" --read "$A/profile/raw"
cmp "$A/profile/sources.tsv" "$X/table/sources.tsv"
cmp "$T/opportunity.tsv" "$X/table/results.tsv"
python3 -I "$D/type-results.py" "$A/profile" "$A/pairs" "$X/prices.tsv"
cmp "$T/validation.tsv" "$X/prices.tsv"
python3 -I "$D/type-transfer.py" "$X/namedLiterals" "$X/typeOutside" "$X/frozen" --fixed "$S" "$A/service"
diff -r "$T/frozen" "$X/frozen"
```

The observer's `cost` includes all first-row VM calls that the
proof would have prevented. `edges` counts the corresponding
stored links. The observer's own price is `analysis`. The actual
intervention charges for a smaller relaxation and all its lookups.
In [validation.tsv](results/type-context/validation.tsv),
the suffixes `all`, `partial` and `zero` show how many buildable
productions connect to the target type. `to_miss` counts exhausted
budgets that become completed negative searches. `prior` and
`paid` here refer to the standalone bank.

To replay every call, do the following in the same workspace.
[type-law.lisp](type-law.lisp) writes the finite count totals
to stderr. [type-prices.py](type-prices.py) compares the search
outputs byte for byte and writes their common digest. The saved service outcomes include
wall time, CPU time and allocation. On a fresh run compare the
other fields and the entire frozen report.

```bash
python3 -I "$D/type-context.py" "$R" "$S" "$X/namedLiterals" "$X/profile"
diff -r "$A/profile" "$X/profile"
python3 -I "$D/type-prices.py" "$R" "$S" "$X/namedLiterals" "$X/typeOutside" "$X/pairs"
diff -r "$A/pairs" "$X/pairs"
python3 -I "$D/type-service.py" "$S" "$X/namedLiterals" "$X/typeOutside" "$X/service" --reference "$A/service" --jobs 2
python3 -I "$D/type-transfer.py" "$X/namedLiterals" "$X/typeOutside" "$X/new" --fixed "$S" "$X/service"
diff -r "$T/frozen" "$X/new"
```

[The frozen tables](results/type-context/frozen) use the ordinary
5M search allowance. Include verification in service. Keep the
independent judge separate. `baseline.tsv` counts differences
between the original `syntaxLoop` release and `namedLiterals`.
The two extra cutoff fields introduced by the receiving kernel
are required to be zero on these control tasks. In `prices.tsv`
there is one row per change in service price. In `comparisons.tsv`
the witness saving and the balance `elsewhere` sum to the total
saving. The reported intervals use the same 10,000 sets of paired
recipe counts as X5. The next check changes the judgment of some
answers without changing the search.

## Which checked answers survive the paired inputs?

Complete [the service restore](#when-can-a-type-still-reach-the-requested-result)
first. [This secondary test](specialized-stress.py) never invokes the
solver. Each original accepted program must still fit its demonstrations
and reproduce its earlier verdict when parsed against the saved state.
[The Lisp judge](required-stress.lisp) then evaluates it against
the paired law and the new finite panel. A nonempty discrepancy
has the form `(inputs expected actual)`. The first difference
suffices within each of the three checks.

```bash
S=$W/specialized-release
R=$D/results/specialized-stress
X=$W/types
A=$X/read
Y=$W/rejudged
mkdir "$Y"
(cd "$R" && sha256sum --quiet -c SHA256SUMS)
python3 -I "$D/stress-prices.py" "$R" "$Y/price-fixed" --fixed "$X/namedLiterals" "$X/typeOutside" "$S" "$A/service"
python3 -I "$D/stress-prices.py" "$R" "$Y/price-original" --original "$S"
python3 -I "$D/stress-prices.py" "$R" "$Y/price-trained" --trained "$W/before-release" "$W/after-release"
for family in fixed original trained; do
  diff -r "$R/price-$family" "$Y/price-$family"
done
```

This verifies all the input, state and answer digests and recalculates
the summaries. To re-evaluate every answer in Lisp, run the following
on the same restores. Per-study output includes unprocessed
observations, allowing comparison of exact counterexamples and cost.

```bash
for side in before after; do
  python3 -I "$D/specialized-stress.py" "$side" "$W/$side-release" "$Y/fixed-$side" --hours h01 --original "$S" --switch "$A/service"
  python3 -I "$D/specialized-stress.py" "$side" "$W/$side-release" "$Y/$side"
done
python3 -I "$D/specialized-stress.py" original "$S" "$Y/original"
for study in original before after fixed-before fixed-after; do
  diff -r "$R/$study" "$Y/$study"
done
```

Each `challenge.tsv` lists counts of additional cases and the
overlaps with earlier examples per recipe. `verdicts.tsv` counts
both the paired and the small-alphabet failures among earlier
successes. They can overlap. In `prices.tsv` positive `saved`
means lower service cost for the second treatment. `prior_shared`
is the saving on common successes judged by the original tests.
`shared` uses both new checks too. `affected.tsv` shows the
recipes for which a judgment changed. `classes.tsv` splits
cost by both earlier and revised judgments. `both` means
`s` to `b` at a fixed solver. `learned` is the change from
`namedLiterals` to `typeOutside` with retraining.
`frozen` changes the receiver alone. `growth` compares the
last hour with the first. The scripts keep setup, training
and extra judging separate from the price of answering.

To inspect the two scans in the first original release, compare
the entries below with `original/counterexamples.tsv`. The two
scans apply pointwise updates. The small calculation checks
the shared composition on the entire input alphabet used by
the generator. Only the ordinary interval is needed to show
the two finite aliases.

```bash
grep -E '^(disc00046|disc00019|disc00594|disc00447)' "$S/v2/gates/results/b71317/score/h01/info/entries.tsv"
python3 -I - <<'PY'
def a(x):
    return x - 2 + x % 3

def b(x):
    return x % 2 - max(1,x)

def c(x):
    return b(a(b(a(a(a(a(x)))))))

for x in range(-15,16):
    observed = x-a(c(x)), c(x)+2
    intended = x-(x%2-2), (x+1)%2+1
    if observed != intended:
        print(x, observed, intended)
    if -6 <= x <= 6:
        assert c(x) == -(x%2) and observed == intended
PY
```
