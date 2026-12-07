#!/bin/bash
# Experiment 2: every arm on the 61 library tasks, one SBCL process at a time, in turns.
cd @ROOT@ || exit 1
for arm in plain weights readings readings+; do
  exp/run.sh "exp/wb-$arm-task.out" exp/writeback.lisp exp/census.sexp "$arm" 100000000 task
done
for arm in readings readings+; do
  exp/run.sh "exp/wb-$arm-family.out" exp/writeback.lisp exp/census.sexp "$arm" 100000000 family
done
tail -n 1 exp/wb-*-task.out exp/wb-*-family.out
