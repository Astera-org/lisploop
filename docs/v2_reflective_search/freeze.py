"""Copy the current kernel and gate inputs for independent long runs.

The destination must be fresh. Task files are copied, not linked. A
subsequent regeneration or edit cannot change a running worker's inputs.
"""

import argparse
import hashlib
from pathlib import Path
from shutil import copy2, copytree

REPO = Path(__file__).resolve().parents[2]


def freeze(folder, other_gates=False, replica=None):
    folder.mkdir(parents=True)
    patterns = ['v2/*.lisp', 'v2/gates/*.lisp', 'v2/gates/*.py', 'v2/gates/*.sexp']
    if other_gates:
        patterns.extend(('docs/claim_c_phase3/data/*.sexp', 'v2/gates/public/*-record.sexp'))
    for pattern in patterns:
        for src in REPO.glob(pattern):
            target = folder / src.relative_to(REPO)
            target.parent.mkdir(parents=True, exist_ok=True)
            copy2(src, target)
    data = Path('v2/gates/results/tasks')
    if other_gates:
        if replica:
            raise ValueError("Use a separate tree for replication")
        copytree(REPO / data, folder / data)
    else:
        copytree(replica or REPO / data / 'x5', folder / data / 'x5')
        copy2(REPO / data / 'library-supply.sexp', folder / data)
    with (folder / 'SHA256SUMS').open('w') as out:
        for p in sorted(q for q in folder.rglob('*') if q.is_file() and q != folder / 'SHA256SUMS'):
            out.write(f'{hashlib.sha256(p.read_bytes()).hexdigest()}  {p.relative_to(folder)}\n')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('folder', type=Path)
    parser.add_argument('--other-gates', action='store_true')
    parser.add_argument('--replica', type=Path, help='Independent generated X5 dataset')
    opts = parser.parse_args()
    freeze(opts.folder, opts.other_gates, opts.replica)
