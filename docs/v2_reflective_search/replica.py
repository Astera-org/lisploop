"""Run one of the fixed independent X5 conditions under the restored tree.

Invoke from the tree's v2/ directory. For deterministic job boundaries use
--steps with a reported cumulative step count. Keep the seed and arm fixed.
"""
import argparse
from pathlib import Path
import runpy
import subprocess
import sys

PACKED = ['--packed', '--split', '--admission']
PAIR = [*PACKED, 'witness-first']
ROOTS = [*PAIR, '--acquisition', 'roots']
CONDITIONS = {
    'b': [],
    'c': [*PACKED, 'compositions', '--acquisition', 'roots'],
    's': PAIR,
    'p': ROOTS,
    't': [*ROOTS, '--transport'],
    'q': [*ROOTS, '--transport', '--confirm-model']
}
SEEDS = [4057, 5581]
CROSS = {
    'p': ROOTS,
    'r': [*ROOTS, '--relations'],
    't': CONDITIONS['t'],
    'u': [*CONDITIONS['t'], '--relations']
}
CROSS_SEEDS = [14503, 17891]
MARKS = [30_000_000_000, 240_000_000_000]
GUIDANCE = ['library', 'no-policy', 'no-guards', 'no-words', 'no-theory']


def main(o):
    run = 'gates/results/' + o.arm + str(o.seed)
    flags = (CROSS if o.cross else CONDITIONS)[o.arm]

    def call(*args):
        cmd = [sys.executable, '-I', *map(str, args)]
        if o.resume:
            cmd.append('--resume')
        print(*cmd, flush=True)
        subprocess.run(cmd, check=True)

    if o.train or o.steps:
        limit = ['--steps', o.steps] if o.steps else ['--seconds', 36000]
        heap = ['--heap', o.heap] if o.heap else []
        publish = ['--at-cells', *MARKS] if o.cross else []
        call('gates/x5.py', '--out', run, '--seed', o.seed, *limit, *heap, *flags, *publish)
    else:
        h = f'c{o.cells}' if o.cells else f'h{o.hour:02d}'
        args = ['gates/x5-score.py', run, '--checkpoint', h, '--jobs', o.jobs]
        if o.cells:
            change = 'no-relations' if '--relations' in flags else 'relations'
            call(*args, '--arms', 'cold', 'full', change, *GUIDANCE, '--skip-ablations')
        elif o.hour in (1, 10):
            if o.cross:
                arms = list(runpy.run_path('gates/x5-score.py')['ARMS'])
                if '--transport' in flags:
                    arms.extend(('no-order','no-degree'))
                arms.extend(('rebuild', 'no-relations' if '--relations' in flags else 'relations'))
                args.extend(['--arms', *arms])
            call(*args)
        else:
            call(*args, '--arms', 'full', '--skip-ablations')
            call(*args, '--arms', *GUIDANCE, '--skip-ablations', '--out',
                 Path(run) / 'guidance' / h)


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--cross', action='store_true', help='Cross relations and transport in the later study')
    p.add_argument('arm', choices=sorted(set(CONDITIONS) | set(CROSS)))
    p.add_argument('seed', type=int, choices=SEEDS+CROSS_SEEDS)
    opts = p.add_mutually_exclusive_group(required=True)
    opts.add_argument('--train', action='store_true')
    opts.add_argument('--steps', type=int)
    opts.add_argument('--hour', type=int, choices=range(1, 11))
    opts.add_argument('--cells', type=int, choices=MARKS, help='score a work checkpoint of the later study')
    p.add_argument('--jobs', type=int, default=1)
    p.add_argument('--heap', type=int, help="SBCL dynamic space in MiB for training")
    p.add_argument('--resume', action='store_true')
    a = p.parse_args()
    variants, orders = (CROSS,CROSS_SEEDS) if a.cross else (CONDITIONS,SEEDS)
    if a.arm not in variants or a.seed not in orders or (a.cells and not a.cross):
        p.error('Unexpected arm or seed for this study')
    if a.steps is not None and a.steps <= 0:
        p.error('Need a positive number of jobs')
    if a.heap is not None and (a.hour or a.cells or a.heap <= 0):
        p.error('Provide a positive heap size with --train or --steps')
    main(a)
