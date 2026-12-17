# pandoc markdown -> PDF for every planning / notes document here.
# Wider text block than the LaTeX default so the tables fit; A4 or letter
# is left to the TeX installation's default paper.
# pandoc/pdf.lua adds pandoc/header.tex to the preamble (Unicode symbols that
# pdflatex lacks, wrapped code blocks) and lets long inline code wrap inside
# tables and paragraphs.
PANDOC_SUPPORT = pandoc/pdf.lua pandoc/header.tex
PANDOC_FLAGS = -f markdown+gfm_auto_identifiers --pdf-engine=pdflatex -V geometry:margin=0.45in -V fontsize=12pt --lua-filter=pandoc/pdf.lua

DOCS = docs/LINEAGE.pdf docs/plan_v2c.pdf docs/plan_v2c_audit.pdf docs/plan_v2c_x4_audit.pdf docs/reflection.pdf docs/reflection_datasets.pdf docs/topological_synthesis.pdf docs/claim_c_reflection_plan.pdf docs/claim_c_audit.pdf docs/claim_c_phase3_4_audit.pdf docs/coarsening_physics_and_biology.pdf v2/README.pdf docs/symmetry.pdf docs/information_routing_and_experimentation.pdf docs/irae_section2_audit.pdf
SBCL ?= sbcl

.PHONY: all test baselines omniglot omniglot-verify omniglot-clean clean

all: $(DOCS)

test:
	$(MAKE) -C v2 test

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
