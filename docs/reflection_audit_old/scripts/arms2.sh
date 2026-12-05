#!/bin/bash
# Experiment 2, second round: the arms again with the rule that a rival is no larger than the
# program in nodes. One SBCL process at a time, in turns.
cd @ROOT@ || exit 1
exp/run.sh exp/wb-plain-r-task.out exp/writeback.lisp exp/census.sexp plain-r 100000000 task
exp/run.sh exp/wb-readings-r-task.out exp/writeback.lisp exp/census.sexp readings-r 100000000 task
exp/run.sh exp/wb-readings-r-family.out exp/writeback.lisp exp/census.sexp readings-r 100000000 family
tail -n 1 exp/wb-plain-r-task.out exp/wb-readings-r-task.out exp/wb-readings-r-family.out
python3 exp/compare.py exp/wb-plain-task.out exp/wb-plain-r-task.out exp/wb-readings-r-task.out exp/wb-readings-r-family.out
