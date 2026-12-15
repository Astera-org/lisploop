SBCL ?= sbcl
SHELL := /bin/bash
BASELINES_DIR := ../baselines
RESULTS_DIR := gates/results
TASKS_DIR := $(RESULTS_DIR)/tasks

.PHONY: all test baselines baselines-full baseline-x1 baseline-x2 baseline-x3 x1 x2 x3 x3-quick x5 x5-quick x5-tasks x6 cegis x7 x7-quick x7-tasks x9 gates public public-quick public-record public-tasks rows distractors tasks library naming unfound sizes alignment sufficiency constants energy x4 x4-all x4-measures vocabulary ceiling anatomy record predictions symmetry symmetry-tasks clean

all: test

# The contracts of the store core and of the synthesizer.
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

x9: | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 4000 --script gates/x9.lisp | tee $(RESULTS_DIR)/x9.txt

# Gate X7 (plan_v2c.md section 7.4, section 11.2): reflection under orthogonal 4-stage ablation
# across both the multi-route 51-operator lifted battery and whole-family-holdout public suites.
$(TASKS_DIR)/x7-lifted.sexp $(TASKS_DIR)/x7-replay.sexp &: gates/make-x7-tasks.py gates/seqlib.py gates/library.sexp | $(RESULTS_DIR)
	python3 -I gates/make-x7-tasks.py $(TASKS_DIR)

x7-tasks: $(TASKS_DIR)/x7-lifted.sexp $(TASKS_DIR)/x7-replay.sexp

x7: x7-tasks public-tasks | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 6000 --script gates/x7.lisp jobs=$(JOBS) | tee $(RESULTS_DIR)/x7.txt

x7-quick: x7-tasks public-tasks | $(RESULTS_DIR)
	$(SBCL) --noinform --dynamic-space-size 6000 --script gates/x7.lisp quick jobs=$(JOBS)

gates: x1 x2 x3 public

# The four task sets from outside: the List Function 250, DreamCoder's list tasks, the SyGuS
# strings by example, and 1D-ARC. 1,476 tasks, each solved alone with no library in scope.
# fetch.sh downloads them (7 MB, each at a pinned commit) to gates/public/data/, which `make
# clean` leaves alone, and the task files made from them are checked against SHA256SUMS.
PUBLIC_TASKS_DIR := $(RESULTS_DIR)/tasks/public
# One process for each two hardware threads: with one for each thread the same run takes twice
# the processor time and is no sooner done.
JOBS ?= $(shell echo $$(( ($$(nproc) + 1) / 2 )))
#JOBS ?= $(shell echo $$(( $$(nproc) ))) # this is about 10% faster on the 7950X3D - but uses twice the memory.
$(PUBLIC_TASKS_DIR)/lf250.sexp: gates/public/fetch.sh gates/make-public-tasks.py gates/public/SHA256SUMS
	bash gates/public/fetch.sh
	python3 -I gates/make-public-tasks.py gates/public/data $(PUBLIC_TASKS_DIR)
	cd $(PUBLIC_TASKS_DIR) && sha256sum -c --quiet $(CURDIR)/gates/public/SHA256SUMS

public-tasks: $(PUBLIC_TASKS_DIR)/lf250.sexp

# A gate for each set: the default search on every task, compared task by task with the set's
# record under gates/public/. It fails when sound programs fall or impostors rise, and prints
# every verdict, program and count of cells that moved. About 26 billion cells: a minute and a
# half on 16 cores, in JOBS processes of under 1 GB each. `make public SETS=lf250` runs one set.
# `sbcl --script gates/public.lisp SET with='(setf *SWITCH* nil)'` runs an ablation against the
# record; the head of gates/public.lisp lists the options.
SETS ?=
public: public-tasks
	set -o pipefail; $(SBCL) --noinform --script gates/public.lisp $(SETS) jobs=$(JOBS) | tee $(RESULTS_DIR)/public.txt

# Each tenth task of each set, compared with its lines of the record. A quarter of a minute.
public-quick: public-tasks
	$(SBCL) --noinform --script gates/public.lisp $(SETS) jobs=$(JOBS) every=10 label=quick

# Write the records again, when a change is meant to move them. Commit them with the change.
public-record: public-tasks
	$(SBCL) --noinform --script gates/public.lisp $(SETS) record jobs=$(JOBS)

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
# The rows of each library task are set by a rule (gates/sufficiency.lisp): its first ten, and
# further rows until the truth of gates/references.sexp beats the best description without it
# by MARGIN bits.
MARGIN ?= 12
$(TASKS_DIR)/library-supply.sexp $(TASKS_DIR)/battery.sexp &: gates/make-tasks.py gates/seqlib.py | $(RESULTS_DIR)
	python3 -I gates/make-tasks.py $(TASKS_DIR) 1200

$(TASKS_DIR)/library-tasks.sexp: $(TASKS_DIR)/library-supply.sexp gates/sufficiency.lisp gates/references.sexp | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 8000 --script gates/sufficiency.lisp $(MARGIN) | tee $(RESULTS_DIR)/sufficiency.txt

tasks: $(TASKS_DIR)/library-tasks.sexp $(TASKS_DIR)/battery.sexp

# X5 and X6 do not run sufficiency.lisp or read the reference programs.
X5_FILES := $(addprefix $(TASKS_DIR)/x5/,catalog.sexp stream.sexp validation.sexp transfer.sexp shift.sexp retention.sexp index.json SHA256SUMS)
$(X5_FILES) &: gates/make-x5-tasks.py gates/make-tasks.py gates/seqlib.py | $(RESULTS_DIR)
	python3 -I gates/make-x5-tasks.py $(TASKS_DIR)/x5

x5-tasks: $(X5_FILES) $(TASKS_DIR)/library-supply.sexp
	cd $(TASKS_DIR)/x5 && sha256sum -c --quiet SHA256SUMS

# The time limit is cumulative. Set X5_OUT to the original run directory
# and X5_EXTRA=--resume to continue an interrupted run or extend its limit.
X5_OUT ?= $(RESULTS_DIR)/x5/$(shell date -u +%Y%m%dT%H%M%S%NZ)
X5_SEED ?= 1901
X5_SECONDS ?= 3600
X5_EXTRA ?=
x5: x5-tasks
	python3 -I gates/x5.py --sbcl $(SBCL) --out "$(X5_OUT)" --seed $(X5_SEED) --seconds $(X5_SECONDS) $(X5_EXTRA)

x5-quick: x5-tasks
	python3 -I gates/x5.py --sbcl $(SBCL) --out "$(X5_OUT)" --seed $(X5_SEED) --steps 260 --trial 150000 --panel 6 $(X5_EXTRA)

.PHONY: x5-score x5-report
X5_CHECKPOINT ?= h01
X5_JOBS ?= 8
X5_REPORT ?= $(X5_RUN)/score/$(X5_CHECKPOINT)
x5-score: x5-tasks
	@test -n "$(X5_RUN)" || { echo 'Supply the training folder in X5_RUN'; exit 2; }
	python3 -I gates/x5-score.py "$(X5_RUN)" --sbcl $(SBCL) --checkpoint $(X5_CHECKPOINT) --jobs $(X5_JOBS) $(X5_EXTRA)

x5-report:
	python3 -I gates/x5-summary.py "$(X5_REPORT)" $(X5_EXTRA)

x6: $(TASKS_DIR)/library-supply.sexp
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 6000 --script gates/x6.lisp | tee $(RESULTS_DIR)/x6.txt

.PHONY: x6-transfer
X6_OUT ?= $(RESULTS_DIR)/x6-transfer/$(shell date -u +%Y%m%dT%H%M%S%NZ)
X6_EXTRA ?=
x6-transfer: $(TASKS_DIR)/library-supply.sexp
	python3 -I gates/x6-transfer.py "$(X6_OUT)" --sbcl $(SBCL) --jobs $(JOBS) $(X6_EXTRA)

# Exploratory self-description. Only executable contracts have assertions.
.PHONY: x8
x8: | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 6000 --script gates/x8.lisp | tee $(RESULTS_DIR)/x8.txt

CEGIS_PANEL ?= catalog
cegis: x5-tasks
	set -e -o pipefail; for n in 3 5 10; do for mode in direct single sequential counterexample; do \
	  $(SBCL) --noinform --dynamic-space-size 6000 --script gates/cegis.lisp $$mode 5000000 $$n $(CEGIS_PANEL) \
	    | tee $(RESULTS_DIR)/cegis-$(CEGIS_PANEL)-$$n-$$mode.sexp; \
	done; done

# Not a gate: the 61 operators posed to the kernel as tasks, alone and as a ladder, with the
# functions it solves saved to gates/results/library.sexp (tracked copy is gates/library.sexp).
# About ten minutes.
library: tasks baseline-x3 | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 20000 --script gates/library.lisp 100000000 | tee $(RESULTS_DIR)/library.txt

# Not a gate: the ladder with 0, 20 and 40 distractors in scope, with a fit measured by its
# place in the order of search, by the flat price of its names, and by names priced by use.
# The counts of use are read from the tracked gates/library.sexp.
naming: baseline-x3 | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 20000 --script gates/naming.lisp | tee $(RESULTS_DIR)/naming.txt

# Not a gate: why ten operators of the Python library are not found. Reads gates/library.sexp.
# About five minutes.
unfound: tasks baseline-x3 | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 20000 --script gates/unfound.lisp | tee $(RESULTS_DIR)/unfound.txt

# Not gates: the size-order rule with a conditional sized three ways; the selection row with
# the output aligned to the input; and whether each library task's rows suffice, given the truth.
sizes: tasks baseline-x3 | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 20000 --script gates/sizes.lisp | tee $(RESULTS_DIR)/sizes.txt

alignment: tasks baseline-x3 | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 20000 --script gates/alignment.lisp | tee $(RESULTS_DIR)/alignment.txt

sufficiency: | $(RESULTS_DIR)
	python3 gates/make-tasks.py $(TASKS_DIR) 1200
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 8000 --script gates/sufficiency.lisp $(MARGIN) | tee $(RESULTS_DIR)/sufficiency.txt

# Not a gate: what a constant should count for, on the ladder and on the library tasks.
constants: tasks baseline-x3 | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 20000 --script gates/constants.lisp | tee $(RESULTS_DIR)/constants.txt

# Not a gate: wrong programs beside the truth of their tasks, under four measures.
energy: tasks baseline-x3 | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 8000 --script gates/energy.lisp | tee $(RESULTS_DIR)/energy.txt

# Experiment X4: the three arms that its gate compares, on the composition battery, with the
# tracked library (gates/library.sexp) in scope. About seven minutes. Any other arm is run with
# `sbcl --script gates/x4.lisp ARM ...`; the arms are listed at the head of gates/x4.lisp.
x4: tasks baseline-x3 | $(RESULTS_DIR)
	set -o pipefail; for arm in plain early tentative; do \
	  $(SBCL) --noinform --dynamic-space-size 20000 --script gates/x4.lisp $$arm || exit 1; \
	done | tee $(RESULTS_DIR)/x4.txt

# Every arm of X4, each in a process of its own, in the order of the table in the README. The
# counts arm reads what the plain arm wrote. About seventeen minutes. Seconds are comparable
# between arms only as far as the machine kept one pace through the run (see the README).
x4-all: tasks baseline-x3 | $(RESULTS_DIR)
	set -o pipefail; for arm in plain shuffled1 shuffled2 counts bylevel early ordered labels types tentative; do \
	  $(SBCL) --noinform --dynamic-space-size 20000 --script gates/x4.lisp $$arm || exit 1; \
	done | tee $(RESULTS_DIR)/x4-all.txt

# Not a gate: arm 2 of X4 under the evidence rule's two other measures of a fit, the flat price
# of its names and names priced by use. The second reads what the plain arm wrote
# (gates/results/x4-plain.txt), so run `make x4` or `make x4-all` first. About two minutes.
x4-measures: tasks baseline-x3 | $(RESULTS_DIR)
	set -o pipefail; for arm in names use; do \
	  $(SBCL) --noinform --dynamic-space-size 20000 --script gates/x4.lisp $$arm || exit 1; \
	done | tee $(RESULTS_DIR)/x4-measures.txt

# Not a gate: the words the kernel chooses for the library it found, and their verb tables.
vocabulary: | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 8000 --script gates/vocabulary.lisp | tee $(RESULTS_DIR)/vocabulary.txt

# Not a gate: what putting off the level below an answer could save, measured on banks built
# as the search builds them, without changing the search. Needs gates/results/x4-bylevel.txt,
# which `sbcl --script gates/x4.lisp bylevel` writes.
ceiling: tasks | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 20000 --script gates/ceiling.lisp | tee $(RESULTS_DIR)/ceiling.txt

# Not a gate: where arm 6 of X4 spends its cells on the held-out tasks, by bank, level and pass
# and by the route of the root problem; then the same search with the root's leaf route alone,
# with each other route's predicted cost weighted by how seldom that route gave an answer, and
# with the predicted cost of every route but the leaf route multiplied by 2, 4, 8 and 16.
# About ten minutes.
anatomy: tasks | $(RESULTS_DIR)
	set -o pipefail; for mode in all leafonly counts 2 4 8 16; do \
	  $(SBCL) --noinform --dynamic-space-size 20000 --script gates/anatomy.lisp tentative 400 $$mode || exit 1; \
	done | tee $(RESULTS_DIR)/anatomy.txt

# Not a gate: the record of a search as two spaces of the store (plan section 7.4), read with
# the group-by and the maps: one small task in full, then the held-out tasks of X4 in the default
# search. Reads gates/library.sexp. About a minute.
record: tasks | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 10000 --script gates/record.lisp | tee $(RESULTS_DIR)/record.txt

# Not a gate: what each step of the default search of X4 cost, beside what its route predicted,
# by what the problem is asked for, by route, and by what the step did (enumerate a level, or
# compare one with the wanted column). The scheduler steps the route whose prediction is lowest,
# so the predictions have to be even across these groups. Reads gates/library.sexp.
# About a minute, and under 1 GB.
predictions: tasks | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 8000 --script gates/predictions.lisp early | tee $(RESULTS_DIR)/predictions.txt

# The task file of the panel for symmetry and reorientation: 450 tasks in sixteen families,
# from fixed seeds. The head of gates/make-symmetry-tasks.py says what each family is for. It
# reads the names of the functions in scope from gates/library.sexp.
$(TASKS_DIR)/symmetry.sexp: gates/make-symmetry-tasks.py gates/seqlib.py gates/library.sexp | $(RESULTS_DIR)
	python3 gates/make-symmetry-tasks.py $(TASKS_DIR)

symmetry-tasks: $(TASKS_DIR)/symmetry.sexp

# Not a gate: the held-out half of that panel in three arms, each in a process of its own: the
# default search, the default search with the law route (law.lisp), and the same with a term
# from a law sized by its own nodes. `sbcl --script gates/symmetry.lisp ARM all` runs both
# halves. Each arm writes a line for each task to gates/results/symmetry-ARM.txt.
symmetry: symmetry-tasks | $(RESULTS_DIR)
	set -o pipefail; for arm in off law term; do \
	  $(SBCL) --noinform --dynamic-space-size 8000 --script gates/symmetry.lisp $$arm || exit 1; \
	done | tee $(RESULTS_DIR)/symmetry.txt

# Remove gate results and all generated baseline data, logs, and scratch copies.
clean:
	rm -rf $(RESULTS_DIR)
	$(MAKE) -C $(BASELINES_DIR) clean
