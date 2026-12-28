# pandoc markdown -> PDF for every planning / notes document here.
# Wider text block than the LaTeX default so the tables fit; A4 or letter
# is left to the TeX installation's default paper.
# pandoc/pdf.lua adds pandoc/header.tex to the preamble (Unicode symbols that
# pdflatex lacks, wrapped code blocks) and lets long inline code wrap inside
# tables and paragraphs.
PANDOC_SUPPORT = pandoc/pdf.lua pandoc/header.tex
PANDOC_FLAGS = -f markdown+gfm_auto_identifiers --pdf-engine=pdflatex -V geometry:margin=0.45in -V fontsize=12pt --lua-filter=pandoc/pdf.lua

DOCS = docs/LINEAGE.pdf docs/plan_v2c.pdf docs/plan_v2c_audit.pdf docs/plan_v2c_x4_audit.pdf docs/reflection.pdf docs/reflection_datasets.pdf docs/topological_synthesis.pdf docs/claim_c_reflection_plan.pdf docs/claim_c_audit.pdf docs/claim_c_phase3_4_audit.pdf docs/coarsening_physics_and_biology.pdf v2/README.pdf docs/symmetry.pdf docs/information_routing_and_experimentation.pdf docs/irae_section2_audit.pdf docs/multilevel_library_audit.pdf docs/v2_propagator_and_kernel_audit.pdf
SBCL ?= sbcl

V2_TARGETS := test fasls gates gates-all gates-quick public public-quick x1 x2 x3 x3-quick x4 x4-all x4-measures x7 x7-quick x9 symmetry physics arc2d multipass multipass-quick pc2 pc2-quick pc3 pc3-quick pc4 pc4-quick pc-all
V2_REQUESTED := $(filter $(V2_TARGETS),$(MAKECMDGOALS))

.PHONY: all figures $(V2_TARGETS) baselines omniglot omniglot-verify omniglot-clean clean

all: figures $(DOCS)

figures:
	python3 docs/figures/generate_charts.py

ifneq ($(V2_REQUESTED),)
$(firstword $(V2_REQUESTED)):
	$(MAKE) -C v2 $(V2_REQUESTED)
ifneq ($(wordlist 2,$(words $(V2_REQUESTED)),$(V2_REQUESTED)),)
$(wordlist 2,$(words $(V2_REQUESTED)),$(V2_REQUESTED)): $(firstword $(V2_REQUESTED))
	@:
endif
else
$(V2_TARGETS):
	$(MAKE) -C v2 $@
endif

baselines:
	$(MAKE) -C baselines

omniglot:
	$(MAKE) -C docs/reflection_datasets omniglot

omniglot-verify:
	$(MAKE) -C docs/reflection_datasets verify

omniglot-clean:
	$(MAKE) -C docs/reflection_datasets clean

%.pdf: %.md $(PANDOC_SUPPORT)
	pandoc $< -o $@ $(PANDOC_FLAGS)

clean:
	rm -f $(DOCS)
