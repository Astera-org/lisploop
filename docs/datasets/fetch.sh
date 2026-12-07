#!/usr/bin/env bash
# Download the public datasets the measurements read, each into a directory of its own under
# data/ (which is not under git). About 210 MB. Nothing is executed from what is downloaded: the
# Python that reads these files is run with -I, and solvers.py is parsed, never imported.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
DATA="${DATA:-$HERE/data}"
get() { mkdir -p "$(dirname "$2")"; [ -s "$2" ] || curl -sS -L -m 600 -o "$2" "$1"; }

# Rule et al., the List Function 250 (ordering files and truth programs), and the human and
# model data of the paper (OSF project gq2hj)
get https://codeload.github.com/joshrule/list_function_250/zip/refs/heads/main "$DATA/listfn/lf250.zip"
[ -d "$DATA/listfn/list_function_250-main" ] || (cd "$DATA/listfn" && unzip -q -o lf250.zip)
for pair in codex:zuf67 enumeration:gtqnd fleet:5wm4e functions:23w9u metagol:6452d7068ea16b0187b696d6 \
            predictions:rjsk5 robustfill:2zng8 stimuli:96bq8 mpl:p8tzf; do
  get "https://osf.io/download/${pair#*:}/" "$DATA/osf/${pair%%:*}.csv"
done
# DreamCoder's list tasks
get https://raw.githubusercontent.com/ellisk42/ec/master/data/list_tasks.json "$DATA/eclist/list_tasks.json"
# Hodel's hand-written solvers of the 400 ARC-AGI-1 training tasks
get https://raw.githubusercontent.com/michaelhodel/arc-dsl/main/solvers.py "$DATA/arcdsl/solvers.py"
# Omniglot, the pen strokes of the 20 evaluation alphabets
get https://github.com/brendenlake/omniglot/raw/master/python/strokes_evaluation.zip "$DATA/omniglot/strokes_evaluation.zip"
[ -d "$DATA/omniglot/strokes_evaluation" ] || (cd "$DATA/omniglot" && unzip -q -o strokes_evaluation.zip)
# OEIS, every sequence's listed terms
get https://oeis.org/stripped.gz "$DATA/oeis/stripped.gz"
echo "data in $DATA"
# The measurements of 6 December 2026 read the files whose sums are in data.sha256. The OEIS file
# is remade daily, so its sum will differ, and with it the 1,000 sequences drawn.
(cd "$DATA" && sha256sum -c --quiet "$HERE/data.sha256") || echo "some files differ from those measured (see above)"
