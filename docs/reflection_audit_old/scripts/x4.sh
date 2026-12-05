#!/bin/bash
# Experiment 3: the X4 battery. One SBCL process at a time, in turns.
cd @ROOT@ || exit 1
S=@ROOT@
exp/run.sh exp/x4-plain.out exp/x4.lisp plain -
exp/run.sh exp/x4-readings-library.out exp/x4.lisp readings $S/exp/census.sexp
exp/run.sh exp/x4-census.out exp/x4.lisp census $S/exp/x4-census.sexp
exp/run.sh exp/x4-readings-battery.out exp/x4.lisp readings $S/exp/x4-census.sexp
tail -n 1 exp/x4-plain.out exp/x4-readings-library.out exp/x4-census.out exp/x4-readings-battery.out
