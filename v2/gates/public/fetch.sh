#!/usr/bin/env bash
# Download the four task sets from outside that gates/public.lisp runs, into gates/public/data/
# (not under git). About 7 MB, and a few seconds. Each is taken at one commit of its repository,
# so the files are the same on every machine; gates/public/SHA256SUMS then checks the task files
# made from them. Only the files that are read are fetched: ellisk42/ec is 3.7 GB as a whole.
#
# Nothing downloaded is run. gates/make-public-tasks.py reads the files as JSON and as text, and
# is run with `python3 -I`.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
DATA="${1:-$HERE/data}"

pin() {  # pin DIRECTORY REPOSITORY COMMIT PATTERN ...: those files of that commit, in DATA/DIRECTORY
  local dir="$DATA/$1" repo="$2" commit="$3"; shift 3
  if [ "$(git -C "$dir" rev-parse HEAD 2>/dev/null)" = "$commit" ]; then return; fi
  rm -rf "$dir"
  git init -q "$dir"
  git -C "$dir" remote add origin "https://github.com/$repo"
  git -C "$dir" sparse-checkout set --no-cone "$@"
  git -C "$dir" fetch -q --depth 1 --filter=blob:none origin "$commit"
  git -C "$dir" -c advice.detachedHead=false checkout -q FETCH_HEAD
  echo "fetched $repo at ${commit:0:7}"
}

# Rule et al., the List Function 250: ordering 1 of each of the 250 functions
pin lf250 joshrule/list_function_250 c6d6f0713de241a4f4d2baa0ec6e928e6d66218a '/json/c*_1.json'
# DreamCoder's list tasks, and the SyGuS strings by example that its repository carries
pin ec ellisk42/ec cb0e63f5c33cd2de360b791038b0f5272750270e '/data/list_tasks.json' '/data/sygus/*.sl'
# Xu, Khalil and Sanner, 1D-ARC
pin 1darc khalil-research/1D-ARC 1e74dc4cb4c58d8160e1fbd0ba638eb745f37147 '/dataset/'
