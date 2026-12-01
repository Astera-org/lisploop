SBCL ?= sbcl
SHELL := /bin/bash
BASELINES_DIR := ../baselines
RESULTS_DIR := gates/results

.PHONY: all test baselines baselines-full baseline-x1 baseline-x2 baseline-x3 x1 x2 x3 x3-quick gates rows distractors tasks library naming clean

all: test

# The contracts of the store core and of the synthesizer. Under a second.
test:
	$(SBCL) --noinform --script tests/run.lisp

# Regenerate the recorded v1/Stage-0 baseline data files in ../baselines/ (verified by SHA256SUMS).
baselines:
	$(MAKE) -C $(BASELINES_DIR)

baselines-full:
	$(MAKE) -C $(BASELINES_DIR) full

baseline-x1:
	@$(MAKE) --no-print-directory -C $(BASELINES_DIR) x1

baseline-x2:
	@$(MAKE) --no-print-directory -C $(BASELINES_DIR) x2

baseline-x3:
	@$(MAKE) --no-print-directory -C $(BASELINES_DIR) x3

$(RESULTS_DIR):
	mkdir -p $@

# The gates of plan_v2c.md section 11.2. Each compares this kernel with the baseline in
# ../baselines/ (building it if absent), and writes what it prints to gates/results/.
x1: baseline-x1 | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 8000 --script gates/x1.lisp | tee $(RESULTS_DIR)/x1.txt

x2: baseline-x2 | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 4000 --script gates/x2.lisp | tee $(RESULTS_DIR)/x2.txt

# About eight minutes. The heap limit is 20 GB; the run has stayed under 6 GB since the term
# table was made weak. Do not run two of these at once.
x3: baseline-x3 | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 20000 --script gates/x3.lisp | tee $(RESULTS_DIR)/x3.txt

# The gate's own run only, without the budget ladder, the ablations and the size-order section.
x3-quick: baseline-x3
	$(SBCL) --noinform --dynamic-space-size 20000 --script gates/x3.lisp quick

gates: x1 x2 x3

# Not a gate: what the index, scan and decode rows of the refinement table buy, each on small
# tasks that need it, solved with the row and without it. There is no baseline for these tasks.
rows: | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 8000 --script gates/rows.lisp | tee $(RESULTS_DIR)/rows.txt

# Not a gate: the ladder of X3 again with 20 and with 40 hand-written distractor functions in
# scope, as a first look at the setting of experiment X4. Several minutes.
distractors: baseline-x3 | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 20000 --script gates/distractors.lisp | tee $(RESULTS_DIR)/distractors.txt

# The task files made from the 61 operators of the Python library of plan section 8.7: one task
# for each operator, and 1,200 composition tasks. Written to gates/results/tasks/, from fixed seeds.
TASKS_DIR := $(RESULTS_DIR)/tasks
$(TASKS_DIR)/library-tasks.sexp: gates/make-tasks.py | $(RESULTS_DIR)
	python3 gates/make-tasks.py $(TASKS_DIR) 1200

tasks: $(TASKS_DIR)/library-tasks.sexp

# Not a gate: the 61 operators posed to the kernel as tasks, alone and as a ladder, with the
# functions it solves saved to gates/results/library.sexp. About ten minutes.
library: tasks baseline-x3 | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 20000 --script gates/library.lisp 100000000 | tee $(RESULTS_DIR)/library.txt

# Not a gate: the ladder with 0, 20 and 40 distractors in scope, with a fit measured by its
# place in the order of search and by the price of its names.
naming: baseline-x3 | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 20000 --script gates/naming.lisp | tee $(RESULTS_DIR)/naming.txt

# Remove gate results and all generated baseline data, logs, and scratch copies.
clean:
	rm -rf $(RESULTS_DIR)
	$(MAKE) -C $(BASELINES_DIR) clean
