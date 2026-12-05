#!/bin/bash
# Experiment 2, controls and a second round. One SBCL process at a time, in turns.
cd @ROOT@ || exit 1
S=@ROOT@
# the kind of problem ignored: every reading is proposed to every problem
ANYKIND=1 exp/run.sh exp/wb-readings-anykind.out exp/writeback.lisp exp/census.sexp readings-r 100000000 task
# the support a reading needs: 1 other task, and 3
SUPPORT=1 exp/run.sh exp/wb-readings-support1.out exp/writeback.lisp exp/census.sexp readings-r 100000000 task
SUPPORT=3 exp/run.sh exp/wb-readings-support3.out exp/writeback.lisp exp/census.sexp readings-r 100000000 task
# a second round: the record of the first round with readings, and readings learned from it
CENSUS_OUT=$S/exp/census2.sexp exp/run.sh exp/wb-round1-record.out exp/writeback.lisp exp/census.sexp readings-r 100000000 task
exp/run.sh exp/wb-round2.out exp/writeback.lisp exp/census2.sexp readings-r 100000000 task
tail -n 1 exp/wb-readings-anykind.out exp/wb-readings-support1.out exp/wb-readings-support3.out exp/wb-round1-record.out exp/wb-round2.out
python3 exp/compare.py exp/wb-readings-r-task.out exp/wb-readings-anykind.out exp/wb-readings-support1.out exp/wb-readings-support3.out exp/wb-round2.out
# experiment 4: patterns over the answers of both censuses
exp/run.sh exp/patterns.out exp/patterns.lisp $S/exp/census.sexp
exp/run.sh exp/patterns2.out exp/patterns.lisp $S/exp/census2.sexp
