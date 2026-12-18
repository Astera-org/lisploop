SBCL ?= sbcl
SHELL := /bin/bash
BASELINES_DIR := ../baselines
RESULTS_DIR := gates/results
TASKS_DIR := $(RESULTS_DIR)/tasks
PUBLIC_TASKS_DIR := $(TASKS_DIR)/public

# Default SBCL worker count by host machine (override with `make JOBS=N`):
#   1. Ryzen 9 7950X3D (192 GB RAM): 32
#   2. Ryzen 9 5950X   (64 GB RAM):  16
#   3. Non-HT server   (e.g. 96-core AWS, 1 thread/core): nproc
CPU_MODEL := $(shell awk -F: '/^model name/ {print $$2; exit}' /proc/cpuinfo 2>/dev/null)
THREADS_PER_CORE := $(shell lscpu 2>/dev/null | awk -F: '/^Thread\(s\) per core:/ {gsub(/ /,"",$$2); print $$2; exit}')
ifneq ($(findstring 7950X3D,$(CPU_MODEL)),)
  JOBS ?= 32
else ifneq ($(findstring 5950,$(CPU_MODEL)),)
  JOBS ?= 16
else ifeq ($(THREADS_PER_CORE),1)
  JOBS ?= $(shell nproc)
else
  JOBS ?= $(shell echo $$(( ($$(nproc) + 1) / 2 )))
endif

# Automatically re-invoke `make -j$(JOBS) -Otarget` across ALL requested command-line goals
# together whenever `-j` was not already supplied, so single suites (`make public`, `make x4`)
# and combined suites (`make gates`, `make x3 x4 public`) share one global worker pool.
HAS_J := $(or $(findstring jobserver,$(MAKEFLAGS)),$(filter -j%,$(MAKEFLAGS)),$(_PARALLEL_ACTIVE))
SERIAL_ONLY := $(filter clean info,$(MAKECMDGOALS))

ifeq ($(and $(if $(HAS_J),,1),$(if $(SERIAL_ONLY),,1)),1)
_GOALS := $(or $(MAKECMDGOALS),all)
.PHONY: _parallel_dispatch $(_GOALS)
$(firstword $(_GOALS)): _parallel_dispatch
	@:
ifneq ($(wordlist 2,$(words $(_GOALS)),$(_GOALS)),)
$(wordlist 2,$(words $(_GOALS)),$(_GOALS)): _parallel_dispatch
	@:
endif
_parallel_dispatch:
	@$(MAKE) --no-print-directory -j$(JOBS) -Otarget _PARALLEL_ACTIVE=1 $(_GOALS)
else

.DELETE_ON_ERROR:

KERNEL_SRCS := $(wildcard *.lisp prelude.sexp gates/common.lisp gates/prelude.lisp gates/ladder.lisp)
SHARD_SCALE := $(shell echo $$(( $(JOBS) > 32 ? 2 : 1 )))

.PHONY: all info test prelude baselines baselines-full baseline-x1 baseline-x2 baseline-x3 \
        x1 x2 x3 x3-quick x7 x7-quick x7-tasks x9 gates gates-all gates-quick \
        public public-quick public-record public-tasks \
        rows distractors tasks library naming unfound sizes alignment sufficiency constants energy \
        x4 x4-all x4-measures vocabulary ceiling anatomy record predictions \
        symmetry symmetry-tasks physics physics-tasks arc2d multipass multipass-quick clean

all: test

info:
	@echo "CPU: $(or $(strip $(CPU_MODEL)),unknown) (threads/core: $(or $(THREADS_PER_CORE),?)) -> JOBS=$(JOBS)"

# The contracts of the store core and of the synthesizer.
test:
	$(SBCL) --noinform --script tests/run.lisp

prelude:
	$(SBCL) --noinform --script gates/prelude.lisp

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

# File-level baseline prerequisites so already-present baselines do not delay `t=0` launch of
# long X3/X1 parts behind `.PHONY` sub-makes when running `make gates`.
BASELINE_X1_FILE := $(BASELINES_DIR)/x1/x1-classes.txt
BASELINE_X2_FILE := $(BASELINES_DIR)/x2/x2-solvers.sexp
BASELINE_X3_FILE := $(BASELINES_DIR)/x3/x3-specs.lisp

$(BASELINE_X1_FILE):
	@$(MAKE) --no-print-directory -C $(BASELINES_DIR) x1

$(BASELINE_X2_FILE):
	@$(MAKE) --no-print-directory -C $(BASELINES_DIR) x2

$(BASELINE_X3_FILE):
	@$(MAKE) --no-print-directory -C $(BASELINES_DIR) x3

$(RESULTS_DIR):
	mkdir -p $@

# --- Gates of plan_v2c.md section 11.2 ---
# Multi-minute gates (X1, X3, Public, X4, Symmetry) expose fine-grained shard/part targets to Make
# ordered longest-path-first so `make -j$(JOBS)` overlaps slow searches across cores and suites.

# Gate X1: split the five 6-leaf law-discovery timing trials across parallel Make jobs.
X1_PARTS_DIR := $(RESULTS_DIR)/.x1-parts
X1_PART_NAMES := p11-0 p11-1 p11-2 p11-3 p11-4 r11-0 r11-1 r11-2 r11-3 r11-4 base
X1_PART_FILES := $(patsubst %,$(X1_PARTS_DIR)/%.part,$(X1_PART_NAMES))

$(X1_PARTS_DIR)/%.part: $(KERNEL_SRCS) gates/x1.lisp $(BASELINE_X1_FILE) | $(RESULTS_DIR)
	@mkdir -p $(X1_PARTS_DIR)
	@$(SBCL) --noinform --dynamic-space-size 6000 --script gates/x1.lisp part=$* out=$@

x1: $(X1_PART_FILES)
	@set -o pipefail; $(SBCL) --noinform --dynamic-space-size 4000 --script gates/x1.lisp assemble=$(X1_PARTS_DIR) | tee $(RESULTS_DIR)/x1.txt
	@rm -rf $(X1_PARTS_DIR)

x2: $(BASELINE_X2_FILE) | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 4000 --script gates/x2.lisp | tee $(RESULTS_DIR)/x2.txt

# Gate X3: 18 independent sections/budgets/ablations/1B-cell runs, launched longest-first.
X3_PARTS_DIR := $(RESULTS_DIR)/.x3-parts
X3_PART_NAMES := s4b-on s4b-off ab-0 ab-2 ab-6 ab-8 main b-1000000000 b-100000000 \
                 ab-1 ab-3 ab-4 ab-5 ab-9 ab-7 b-10000000 b-1000000 s4a
X3_PART_FILES := $(patsubst %,$(X3_PARTS_DIR)/%.part,$(X3_PART_NAMES))

$(X3_PARTS_DIR)/%.part: $(KERNEL_SRCS) gates/x3.lisp $(BASELINE_X3_FILE) | $(RESULTS_DIR)
	@mkdir -p $(X3_PARTS_DIR)
	@$(SBCL) --noinform --dynamic-space-size $(if $(filter s4b-% b-1000000000,$*),16000,8000) \
	  --script gates/x3.lisp part=$* out=$@

x3: $(X3_PART_FILES)
	@set -o pipefail; $(SBCL) --noinform --dynamic-space-size 4000 --script gates/x3.lisp assemble=$(X3_PARTS_DIR) | tee $(RESULTS_DIR)/x3.txt
	@rm -rf $(X3_PARTS_DIR)

# The gate's own run only, without the budget ladder, the ablations and the size-order section.
x3-quick: $(BASELINE_X3_FILE)
	$(SBCL) --noinform --dynamic-space-size 12000 --script gates/x3.lisp quick

x9: | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 4000 --script gates/x9.lisp | tee $(RESULTS_DIR)/x9.txt

# Gate X7 (plan_v2c.md section 7.4, section 11.2): reflection under orthogonal 4-stage ablation.
# Prefix `+` passes Make's FIFO jobserver to x7-run-pool so `make gates x7` shares JOBS cleanly.
$(TASKS_DIR)/x7-lifted.sexp $(TASKS_DIR)/x7-replay.sexp &: gates/make-x7-tasks.py | $(RESULTS_DIR)
	python3 -I gates/make-x7-tasks.py $(TASKS_DIR)

x7-tasks: $(TASKS_DIR)/x7-lifted.sexp

x7: x7-tasks public-tasks | $(RESULTS_DIR)
	+set -o pipefail; $(SBCL) --noinform --dynamic-space-size 6000 --script gates/x7.lisp jobs=$(JOBS) | tee $(RESULTS_DIR)/x7.txt

x7-quick: x7-tasks public-tasks | $(RESULTS_DIR)
	+$(SBCL) --noinform --dynamic-space-size 6000 --script gates/x7.lisp quick jobs=$(JOBS)

# Order longest-critical-path suites (x3, x1) ahead of shorter shards (public, x2, x9) so Make
# launches the 1B-cell X3 searches and 6-leaf X1 trials at t=0 rather than after public finishes.
gates: x3 x1 public x2

gates-all: x3 x1 x7 public test x2 x9

gates-quick: x1 x3-quick x7-quick public-quick test x2 x9

# --- The four public task sets (lf250, eclist, sygus, 1darc: 1,476 tasks) ---
$(PUBLIC_TASKS_DIR)/lf250.sexp $(PUBLIC_TASKS_DIR)/eclist.sexp $(PUBLIC_TASKS_DIR)/sygus.sexp $(PUBLIC_TASKS_DIR)/1darc.sexp &: \
    gates/public/fetch.sh gates/make-public-tasks.py gates/public/SHA256SUMS | $(RESULTS_DIR)
	bash gates/public/fetch.sh
	python3 -I gates/make-public-tasks.py gates/public/data $(PUBLIC_TASKS_DIR)
	cd $(PUBLIC_TASKS_DIR) && sha256sum -c --quiet $(CURDIR)/gates/public/SHA256SUMS

public-tasks: $(PUBLIC_TASKS_DIR)/lf250.sexp

SETS ?=
PUBLIC_ACTIVE_SETS := $(or $(SETS),lf250 eclist sygus 1darc)
PUBLIC_HEAVY_ORDER := $(filter $(PUBLIC_ACTIVE_SETS),1darc lf250 sygus eclist)

SHARDS_1darc  := $(shell echo $$(( 32 * $(SHARD_SCALE) )))
SHARDS_lf250  := $(shell echo $$(( 16 * $(SHARD_SCALE) )))
SHARDS_sygus  := $(shell echo $$((  8 * $(SHARD_SCALE) )))
SHARDS_eclist := $(shell echo $$((  8 * $(SHARD_SCALE) )))

SHARDS_QUICK_1darc  := 8
SHARDS_QUICK_lf250  := 4
SHARDS_QUICK_sygus  := 4
SHARDS_QUICK_eclist := 4

PUBLIC_PART_FILES := $(foreach s,$(PUBLIC_HEAVY_ORDER),$(foreach i,$(shell seq 0 $$(( $(SHARDS_$(s)) - 1 ))),$(RESULTS_DIR)/public-$(s).part-$(i)))
PUBLIC_QUICK_PART_FILES := $(foreach s,$(PUBLIC_HEAVY_ORDER),$(foreach i,$(shell seq 0 $$(( $(SHARDS_QUICK_$(s)) - 1 ))),$(RESULTS_DIR)/public-$(s)-quick.part-$(i)))

define PUBLIC_SET_RULES
$(RESULTS_DIR)/public-$(1).part-%: $(KERNEL_SRCS) gates/public.lisp public-tasks | $(RESULTS_DIR)
	@$$(SBCL) --noinform --dynamic-space-size 6000 --script gates/public.lisp $(1) shard=$$*/$$(SHARDS_$(1))

$(RESULTS_DIR)/public-$(1)-quick.part-%: $(KERNEL_SRCS) gates/public.lisp public-tasks | $(RESULTS_DIR)
	@$$(SBCL) --noinform --dynamic-space-size 4000 --script gates/public.lisp $(1) every=10 label=quick shard=$$*/$$(SHARDS_QUICK_$(1))
endef
$(foreach s,1darc lf250 sygus eclist,$(eval $(call PUBLIC_SET_RULES,$(s))))

public: $(PUBLIC_PART_FILES)
	@set -o pipefail; $(SBCL) --noinform --dynamic-space-size 4000 --script gates/public.lisp $(SETS) merge=auto | tee $(RESULTS_DIR)/public.txt

public-quick: $(PUBLIC_QUICK_PART_FILES)
	@$(SBCL) --noinform --dynamic-space-size 4000 --script gates/public.lisp $(SETS) every=10 label=quick merge=auto

public-record: $(PUBLIC_PART_FILES)
	@$(SBCL) --noinform --dynamic-space-size 4000 --script gates/public.lisp $(SETS) record merge=auto

# --- Measurements and auxiliary benchmarks ---

rows: | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 8000 --script gates/rows.lisp | tee $(RESULTS_DIR)/rows.txt

distractors: baseline-x3 | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 16000 --script gates/distractors.lisp | tee $(RESULTS_DIR)/distractors.txt

MARGIN ?= 12
$(TASKS_DIR)/library-tasks.sexp $(TASKS_DIR)/battery.sexp &: gates/make-tasks.py gates/seqlib.py gates/sufficiency.lisp gates/references.sexp | $(RESULTS_DIR)
	python3 gates/make-tasks.py $(TASKS_DIR) 1200
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 8000 --script gates/sufficiency.lisp $(MARGIN) | tee $(RESULTS_DIR)/sufficiency.txt

tasks: $(TASKS_DIR)/library-tasks.sexp

library: tasks baseline-x3 | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 16000 --script gates/library.lisp 100000000 | tee $(RESULTS_DIR)/library.txt

naming: baseline-x3 | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 16000 --script gates/naming.lisp | tee $(RESULTS_DIR)/naming.txt

unfound: tasks baseline-x3 | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 16000 --script gates/unfound.lisp | tee $(RESULTS_DIR)/unfound.txt

sizes: tasks baseline-x3 | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 16000 --script gates/sizes.lisp | tee $(RESULTS_DIR)/sizes.txt

alignment: tasks baseline-x3 | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 16000 --script gates/alignment.lisp | tee $(RESULTS_DIR)/alignment.txt

sufficiency: | $(RESULTS_DIR)
	python3 gates/make-tasks.py $(TASKS_DIR) 1200
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 8000 --script gates/sufficiency.lisp $(MARGIN) | tee $(RESULTS_DIR)/sufficiency.txt

constants: tasks baseline-x3 | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 16000 --script gates/constants.lisp | tee $(RESULTS_DIR)/constants.txt

energy: tasks baseline-x3 | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 8000 --script gates/energy.lisp | tee $(RESULTS_DIR)/energy.txt

# --- Experiment X4: parallel balanced shards across all requested arms ---
X4_PLAIN_SHARDS := $(shell echo $$(( 16 * $(SHARD_SCALE) )))
X4_ARM_SHARDS   := $(shell echo $$((  8 * $(SHARD_SCALE) )))

X4_INDEP_ARMS := shuffled1 shuffled2 bylevel early ordered labels types tentative names
X4_DEP_ARMS   := counts use

$(RESULTS_DIR)/x4-plain.part-%: $(KERNEL_SRCS) gates/x4.lisp gates/library.sexp tasks $(BASELINE_X3_FILE) | $(RESULTS_DIR)
	@$(SBCL) --noinform --dynamic-space-size 6000 --script gates/x4.lisp plain shard=$*/$(X4_PLAIN_SHARDS)

$(RESULTS_DIR)/.x4-plain.summary: $(foreach i,$(shell seq 0 $$(( $(X4_PLAIN_SHARDS) - 1 ))),$(RESULTS_DIR)/x4-plain.part-$(i))
	@$(SBCL) --noinform --dynamic-space-size 4000 --script gates/x4.lisp plain merge=$(X4_PLAIN_SHARDS) > $@

define X4_INDEP_RULE
$(RESULTS_DIR)/x4-$(1).part-%: $(KERNEL_SRCS) gates/x4.lisp gates/library.sexp tasks $(BASELINE_X3_FILE) | $(RESULTS_DIR)
	@$$(SBCL) --noinform --dynamic-space-size 6000 --script gates/x4.lisp $(1) shard=$$*/$$(X4_ARM_SHARDS)

$(RESULTS_DIR)/.x4-$(1).summary: $(foreach i,$(shell seq 0 $$(( $(X4_ARM_SHARDS) - 1 ))),$(RESULTS_DIR)/x4-$(1).part-$(i))
	@$$(SBCL) --noinform --dynamic-space-size 4000 --script gates/x4.lisp $(1) merge=$$(X4_ARM_SHARDS) > $$@
endef
$(foreach a,$(X4_INDEP_ARMS),$(eval $(call X4_INDEP_RULE,$(a))))

define X4_DEP_RULE
$(RESULTS_DIR)/x4-$(1).part-%: $(KERNEL_SRCS) gates/x4.lisp gates/library.sexp tasks $(BASELINE_X3_FILE) $(RESULTS_DIR)/.x4-plain.summary | $(RESULTS_DIR)
	@$$(SBCL) --noinform --dynamic-space-size 6000 --script gates/x4.lisp $(1) shard=$$*/$$(X4_ARM_SHARDS)

$(RESULTS_DIR)/.x4-$(1).summary: $(foreach i,$(shell seq 0 $$(( $(X4_ARM_SHARDS) - 1 ))),$(RESULTS_DIR)/x4-$(1).part-$(i))
	@$$(SBCL) --noinform --dynamic-space-size 4000 --script gates/x4.lisp $(1) merge=$$(X4_ARM_SHARDS) > $$@
endef
$(foreach a,$(X4_DEP_ARMS),$(eval $(call X4_DEP_RULE,$(a))))

X4_ARMS := plain early tentative
x4: $(patsubst %,$(RESULTS_DIR)/.x4-%.summary,$(X4_ARMS))
	@cat $(patsubst %,$(RESULTS_DIR)/.x4-%.summary,$(X4_ARMS)) | tee $(RESULTS_DIR)/x4.txt
	@rm -f $(patsubst %,$(RESULTS_DIR)/.x4-%.summary,$(X4_ARMS))

X4_ALL_ARMS := plain shuffled1 shuffled2 counts bylevel early ordered labels types tentative
x4-all: $(patsubst %,$(RESULTS_DIR)/.x4-%.summary,$(X4_ALL_ARMS))
	@cat $(patsubst %,$(RESULTS_DIR)/.x4-%.summary,$(X4_ALL_ARMS)) | tee $(RESULTS_DIR)/x4-all.txt
	@rm -f $(patsubst %,$(RESULTS_DIR)/.x4-%.summary,$(X4_ALL_ARMS))

X4_MEASURES_ARMS := names use
x4-measures: $(patsubst %,$(RESULTS_DIR)/.x4-%.summary,$(X4_MEASURES_ARMS))
	@cat $(patsubst %,$(RESULTS_DIR)/.x4-%.summary,$(X4_MEASURES_ARMS)) | tee $(RESULTS_DIR)/x4-measures.txt
	@rm -f $(RESULTS_DIR)/.x4-plain.summary $(patsubst %,$(RESULTS_DIR)/.x4-%.summary,$(X4_MEASURES_ARMS))

vocabulary: | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 8000 --script gates/vocabulary.lisp | tee $(RESULTS_DIR)/vocabulary.txt

ceiling: tasks $(RESULTS_DIR)/.x4-bylevel.summary | $(RESULTS_DIR)
	@rm -f $(RESULTS_DIR)/.x4-bylevel.summary
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 16000 --script gates/ceiling.lisp | tee $(RESULTS_DIR)/ceiling.txt

anatomy: tasks | $(RESULTS_DIR)
	set -o pipefail; for mode in all leafonly counts 2 4 8 16; do \
	  $(SBCL) --noinform --dynamic-space-size 16000 --script gates/anatomy.lisp tentative 400 $$mode || exit 1; \
	done | tee $(RESULTS_DIR)/anatomy.txt

record: tasks | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 10000 --script gates/record.lisp | tee $(RESULTS_DIR)/record.txt

predictions: tasks | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 8000 --script gates/predictions.lisp early | tee $(RESULTS_DIR)/predictions.txt

# --- Symmetry & reorientation panel (450 tasks, 3 arms sharded in parallel) ---
$(TASKS_DIR)/symmetry.sexp: gates/make-symmetry-tasks.py gates/seqlib.py gates/library.sexp | $(RESULTS_DIR)
	python3 gates/make-symmetry-tasks.py $(TASKS_DIR)

symmetry-tasks: $(TASKS_DIR)/symmetry.sexp

SYM_SHARDS := $(shell echo $$(( 12 * $(SHARD_SCALE) )))
SYM_ARMS   := off law term

define SYM_ARM_RULE
$(RESULTS_DIR)/symmetry-$(1).part-%: $(KERNEL_SRCS) gates/symmetry.lisp gates/library.sexp symmetry-tasks | $(RESULTS_DIR)
	@$$(SBCL) --noinform --dynamic-space-size 6000 --script gates/symmetry.lisp $(1) shard=$$*/$$(SYM_SHARDS)

$(RESULTS_DIR)/.symmetry-$(1).summary: $(foreach i,$(shell seq 0 $$(( $(SYM_SHARDS) - 1 ))),$(RESULTS_DIR)/symmetry-$(1).part-$(i))
	@$$(SBCL) --noinform --dynamic-space-size 4000 --script gates/symmetry.lisp $(1) merge=$$(SYM_SHARDS) > $$@
endef
$(foreach a,$(SYM_ARMS),$(eval $(call SYM_ARM_RULE,$(a))))

symmetry: $(patsubst %,$(RESULTS_DIR)/.symmetry-%.summary,$(SYM_ARMS))
	@cat $(patsubst %,$(RESULTS_DIR)/.symmetry-%.summary,$(SYM_ARMS)) | tee $(RESULTS_DIR)/symmetry.txt
	@rm -f $(patsubst %,$(RESULTS_DIR)/.symmetry-%.summary,$(SYM_ARMS))

# --- Physics & 2D ARC-AGI benchmarks ---
$(TASKS_DIR)/physics.sexp $(TASKS_DIR)/physics-stage0.sexp &: gates/make-physics-tasks.py | $(RESULTS_DIR)
	python3 -I gates/make-physics-tasks.py $(TASKS_DIR)

physics-tasks: $(TASKS_DIR)/physics.sexp

physics: physics-tasks | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 6000 --script gates/physics.lisp jobs=$(JOBS) | tee $(RESULTS_DIR)/physics.txt

arc2d: | $(RESULTS_DIR)
	set -o pipefail; $(SBCL) --noinform --dynamic-space-size 6000 --script gates/arc2d.lisp jobs=$(JOBS) | tee $(RESULTS_DIR)/arc2d.txt

multipass: public-tasks symmetry-tasks physics-tasks | $(RESULTS_DIR)
	+set -o pipefail; $(SBCL) --noinform --dynamic-space-size 6000 --script gates/multipass.lisp jobs=$(JOBS) | tee $(RESULTS_DIR)/multipass.txt

multipass-quick: public-tasks symmetry-tasks physics-tasks | $(RESULTS_DIR)
	+$(SBCL) --noinform --dynamic-space-size 6000 --script gates/multipass.lisp quick jobs=$(JOBS)

# Remove gate results and all generated baseline data, logs, and scratch copies.
clean:
	rm -rf $(RESULTS_DIR)
	$(MAKE) -C $(BASELINES_DIR) clean

endif
