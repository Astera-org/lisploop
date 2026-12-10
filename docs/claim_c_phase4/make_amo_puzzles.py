#!/usr/bin/env python3
"""Wrapper invoking compiled SBCL generator make_amo_puzzles.lisp (< 1s for 200 boards)."""
from pathlib import Path
import subprocess
import sys

here = Path(__file__).resolve().parent
out_dir = sys.argv[1] if len(sys.argv) > 1 else str(here / "data")
subprocess.run(
    ["sbcl", "--noinform", "--dynamic-space-size", "2000", "--script", str(here / "make_amo_puzzles.lisp"), out_dir],
    check=True,
)
