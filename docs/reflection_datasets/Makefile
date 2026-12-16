# Out-of-tree, parallel Make build for Omniglot Rung 1 & v2 glyph verification.
#
# All intermediate caches (.pkl, .json) and default outputs live outside the git
# working tree under BUILD_DIR (default: ~/.cache/lisploop/omniglot).
#
# Usage:
#   make -C docs/reflection_datasets omniglot             # full report + samples + v2 verify (-j nproc)
#   make -C docs/reflection_datasets verify               # fast path: model + samples + v2 verify only
#   make -C docs/reflection_datasets report               # full report + samples (skip v2 verify)
#   make -C docs/reflection_datasets clean                # remove out-of-tree BUILD_DIR
#
# Overrideable variables:
#   OMNI_DIR    path to Omniglot data (strokes_background, strokes_evaluation, images_evaluation, all_runs)
#   BUILD_DIR   out-of-tree cache & intermediate build directory
#   KERNEL_DIR  path to v2/ kernel directory verified by omniglot_v2_verify.lisp
#   OUT_REPORT  destination path for omniglot-rung1.txt
#   OUT_SAMPLES destination path for omniglot-samples.sexp
#   OUT_VERIFY  destination path for omniglot-v2-verify.txt
#   JOBS        parallelism level (default: nproc)

SHELL := /bin/bash
.DELETE_ON_ERROR:
.SECONDARY:

HERE := $(CURDIR)
ROOT := $(abspath $(HERE)/../..)

PYTHON ?= python3 -I
SBCL ?= sbcl
JOBS ?= $(shell nproc)

OMNI_DIR ?= $(ROOT)/docs/datasets/data/omniglot
BUILD_DIR ?= $(or $(XDG_CACHE_HOME),$(HOME)/.cache)/lisploop/omniglot
KERNEL_DIR ?= $(ROOT)/v2

OMNI := $(abspath $(OMNI_DIR))
BUILD := $(abspath $(BUILD_DIR))
KERNEL := $(abspath $(KERNEL_DIR))

OUT_REPORT ?= $(BUILD)/omniglot-rung1.txt
OUT_SAMPLES ?= $(BUILD)/omniglot-samples.sexp
OUT_VERIFY ?= $(BUILD)/omniglot-v2-verify.txt

SCRIPT := $(HERE)/omniglot_rung1.py
VERIFY_LISP := $(HERE)/omniglot_v2_verify.lisp
KERNEL_SRCS := $(wildcard $(KERNEL)/*.lisp $(KERNEL)/gates/common.lisp)

MANIFEST := $(BUILD)/manifest.json
MODEL := $(BUILD)/model.pkl
PNG_HASHES := $(BUILD)/png_hashes.json

BG_IDS := 00 01 02 03 04 05 06 07 08 09 10 11 12 13 14 15 16 17 18 19 \
          20 21 22 23 24 25 26 27 28 29
EV_IDS := 00 01 02 03 04 05 06 07 08 09 10 11 12 13 14 15 16 17 18 19
WITHIN_IDS := 00 01 02 03 04 05 06 07 08 09 10 11 12 13 14 15 16 17 18 19 \
              20 21 22 23 24 25 26 27 28 29 30 31 32 33 34 35 36 37 38 39 \
              40 41 42 43 44 45 46 47 48 49 50 51 52 53 54 55 56 57 58 59 \
              60 61 62 63 64 65 66 67 68 69 70 71 72 73 74 75 76 77 78 79
OFFICIAL_IDS := 01 02 03 04 05 06 07 08 09 10 11 12 13 14 15 16 17 18 19 20

BG_REPS := $(addprefix $(BUILD)/bg_reps/bg_,$(addsuffix .pkl,$(BG_IDS)))
EV_REPS := $(addprefix $(BUILD)/ev_reps/ev_,$(addsuffix .pkl,$(EV_IDS)))
EV_STATS := $(addprefix $(BUILD)/ev_stats/ev_,$(addsuffix .json,$(EV_IDS)))
WITHIN_RUNS := $(addprefix $(BUILD)/within/run_,$(addsuffix .json,$(WITHIN_IDS)))

HAS_OFFICIAL := $(and $(wildcard $(OMNI)/all_runs/run01),$(wildcard $(OMNI)/images_evaluation))
ifneq ($(HAS_OFFICIAL),)
PNG_HASH_PARTS := $(addprefix $(BUILD)/png_hashes/im_,$(addsuffix .json,$(EV_IDS)))
OFFICIAL_IMGS := $(addprefix $(BUILD)/official_img/run,$(addsuffix .pkl,$(OFFICIAL_IDS)))
OFFICIAL_RUNS := $(addprefix $(BUILD)/official/run,$(addsuffix .json,$(OFFICIAL_IDS)))
OFFICIAL_FLAG := --official-dir "$(BUILD)/official"
else
PNG_HASH_PARTS :=
OFFICIAL_IMGS :=
OFFICIAL_RUNS :=
OFFICIAL_FLAG :=
endif

HAS_J := $(or $(findstring jobserver,$(MAKEFLAGS)),$(filter -j%,$(MAKEFLAGS)))

.PHONY: all omniglot report verify clean _omniglot-build _report-build _verify-build

all: omniglot

ifeq ($(HAS_J),)
omniglot:
	@$(MAKE) --no-print-directory -j$(JOBS) _omniglot-build

report:
	@$(MAKE) --no-print-directory -j$(JOBS) _report-build

verify:
	@$(MAKE) --no-print-directory -j$(JOBS) _verify-build
else
omniglot: _omniglot-build
report: _report-build
verify: _verify-build
endif

_omniglot-build: $(OUT_REPORT) $(OUT_VERIFY)
	@cat "$(OUT_VERIFY)"

_report-build: $(OUT_REPORT) $(OUT_SAMPLES)
	@echo "Omniglot report: $(OUT_REPORT)"

_verify-build: $(OUT_VERIFY)
	@cat "$(OUT_VERIFY)"

# 0. Dataset manifest & deterministic 80 within-alphabet splits (directory scan only, <50ms)
$(MANIFEST): $(SCRIPT) $(OMNI)/strokes_background $(OMNI)/strokes_evaluation
	@test -d "$(OMNI)/strokes_background" || { echo "Missing Omniglot data at $(OMNI)"; exit 1; }
	@$(PYTHON) "$(SCRIPT)" --stage manifest --omni-dir "$(OMNI)" --out "$@"

# 1. Per-alphabet stroke parsing, welding, and arc extraction (30 bg + 20 ev in parallel)
$(BUILD)/bg_reps/bg_%.pkl: $(SCRIPT) $(MANIFEST)
	@$(PYTHON) "$(SCRIPT)" --stage parse-bg --omni-dir "$(OMNI)" --manifest "$(MANIFEST)" --idx $* --out "$@"

$(BUILD)/ev_reps/ev_%.pkl: $(SCRIPT) $(MANIFEST)
	@$(PYTHON) "$(SCRIPT)" --stage parse-ev --omni-dir "$(OMNI)" --manifest "$(MANIFEST)" --idx $* --out "$@"

# 2. Unsupervised background codebook (K=32) & spatial radical library (M=64)
$(MODEL): $(SCRIPT) $(MANIFEST) $(BG_REPS)
	@$(PYTHON) "$(SCRIPT)" --stage train-model --bg-dir "$(BUILD)/bg_reps" --manifest "$(MANIFEST)" --out "$@"

# 3A. Per-alphabet topological invariance & MDL compression stats (20 in parallel)
$(BUILD)/ev_stats/ev_%.json: $(SCRIPT) $(BUILD)/ev_reps/ev_%.pkl $(MODEL)
	@$(PYTHON) "$(SCRIPT)" --stage ev-stats --ev-file "$(BUILD)/ev_reps/ev_$*.pkl" --model "$(MODEL)" --out "$@"

# 3B. 80 within-alphabet 20-way 1-shot runs (80 independent targets in parallel)
$(BUILD)/within/run_%.json: $(SCRIPT) $(MANIFEST) $(MODEL) $(EV_REPS)
	@$(PYTHON) "$(SCRIPT)" --stage within-run --manifest "$(MANIFEST)" --ev-dir "$(BUILD)/ev_reps" --model "$(MODEL)" --run-idx $* --out "$@"

# 3C. Official Lake et al. (2015) all_runs: per-alphabet PNG hashing + per-run image extraction & scoring
$(BUILD)/png_hashes/im_%.json: $(SCRIPT) $(MANIFEST)
	@$(PYTHON) "$(SCRIPT)" --stage png-hash --omni-dir "$(OMNI)" --manifest "$(MANIFEST)" --idx $* --out "$@"

$(PNG_HASHES): $(SCRIPT) $(MANIFEST) $(PNG_HASH_PARTS)
	@$(PYTHON) "$(SCRIPT)" --stage merge-png-hashes --in-dir "$(BUILD)/png_hashes" --manifest "$(MANIFEST)" --out "$@"

$(BUILD)/official_img/run%.pkl: $(SCRIPT) $(PNG_HASHES)
	@$(PYTHON) "$(SCRIPT)" --stage official-img --omni-dir "$(OMNI)" --png-hashes "$(PNG_HASHES)" --run-idx $* --out "$@"

$(BUILD)/official/run%.json: $(SCRIPT) $(MANIFEST) $(MODEL) $(BUILD)/official_img/run%.pkl $(EV_REPS)
	@$(PYTHON) "$(SCRIPT)" --stage official-run --official-img "$(BUILD)/official_img/run$*.pkl" --manifest "$(MANIFEST)" --ev-dir "$(BUILD)/ev_reps" --model "$(MODEL)" --out "$@"

# 4. Export 16 sample glyph programs + radicals to S-expression file for v2/
$(OUT_SAMPLES): $(SCRIPT) $(MANIFEST) $(MODEL) $(EV_REPS)
	@$(PYTHON) "$(SCRIPT)" --stage export-samples --manifest "$(MANIFEST)" --ev-dir "$(BUILD)/ev_reps" --model "$(MODEL)" --out "$@"

# 5. Assemble final report from all cached stage outputs
$(OUT_REPORT): $(SCRIPT) $(MANIFEST) $(MODEL) $(EV_STATS) $(WITHIN_RUNS) $(OFFICIAL_RUNS) $(OUT_SAMPLES)
	@$(PYTHON) "$(SCRIPT)" --stage assemble-report \
	  --manifest "$(MANIFEST)" \
	  --model "$(MODEL)" \
	  --ev-stats-dir "$(BUILD)/ev_stats" \
	  --within-dir "$(BUILD)/within" \
	  $(OFFICIAL_FLAG) \
	  --samples-path "$(OUT_SAMPLES)" \
	  --out "$@"

# 6. Verify exported Omniglot glyph & radical programs inside v2/
$(OUT_VERIFY): $(OUT_SAMPLES) $(VERIFY_LISP) $(KERNEL_SRCS)
	@mkdir -p "$(dir $@)"
	@tmp="$@.tmp.$$$$"; \
	$(SBCL) --noinform --dynamic-space-size 3000 --script "$(VERIFY_LISP)" \
	  kernel-dir="$(KERNEL)" samples="$(OUT_SAMPLES)" > "$$tmp" && mv "$$tmp" "$@"

clean:
	rm -rf "$(BUILD)"
