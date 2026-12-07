#!/bin/bash
# Experiment 3, second half: weights alone, and weights with readings. One SBCL process at a time.
cd @ROOT@ || exit 1
S=@ROOT@
exp/run.sh exp/x4-weights.out exp/x4w.lisp $S/exp/x4-census.sexp
exp/run.sh exp/x4-weights-readings-library.out exp/x4w.lisp $S/exp/x4-census.sexp $S/exp/census.sexp
head -n 2 exp/x4-weights.out
tail -n 1 exp/x4-weights.out exp/x4-weights-readings-library.out
python3 exp/diff-verdicts.py exp/x4-weights.out exp/x4-weights-readings-library.out
