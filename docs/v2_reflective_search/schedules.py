"""Paired comparisons across address and pointwise synthesis schedules."""
import argparse
import csv
import sys
from pathlib import Path
from runpy import run_path

load = run_path(str(Path(__file__).with_name('ordering.py')))
read, compare = load['load'], load['compare']


def names(tag, versions, suite):
    return [f'{tag}-{v}-{suite}' for v in versions]


def sets():
    for kind in ('axis','val'):
        for mode in ('blind','batch'):
            suite = f'{kind}-{mode}'
            if kind == 'axis':
                old = [f'pos1-{k}-{mode}' for k in ('factor9-pullback','factor9-factor','factor10-factor')]
            elif mode == 'blind':
                old = ['factor7-value-factor','factor10-value-factor']
            else:
                old = ['factor8-value-batch-factor','factor10-value-batch-factor']
            order = old + names('preserve', ['factor11','factor12','factor13'], suite)
            shape = order[-1:] + names('product', ['rect1','rect2'], suite)
            review = names('legal', ['rect6','rect7','rect8'], suite)
            yield 'order', suite, order, 2_000_000
            yield 'domain', suite, shape, 2_000_000
            yield 'review', suite, shape[-1:] + review, 2_000_000
    yield 'order', 'val-counterexample', ['factor8-value-counterexample-factor',
                                         'factor10-value-counterexample-factor'], 2_000_000
    yield 'order', 'val-batch-8', ['factor8-value-8-batch-factor','factor13-value-8-batch-factor'], 8_000_000


def rows(root):
    for step, suite, inputs, cap in sets():
        paths = [root / (f + '.txt') for f in inputs]
        for r in compare(paths, cap):
            yield dict(step=step, suite=suite, **r)
        if step == 'review' and suite.endswith('-blind'):
            # The totality assumption belongs strictly to review. Search
            # and the actual candidate must still be identical by task.
            def immutable(path):
                return {k:tuple(r[f] for f in ('program','search','route','winner'))
                        for k,r in read(path, cap).items()}
            base = immutable(paths[0])
            for p in paths[1:]:
                assert immutable(p) == base, p


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('root', type=Path)
    data = list(rows(parser.parse_args().root))
    w = csv.DictWriter(sys.stdout, fieldnames=data[0].keys(), delimiter='\t', lineterminator='\n')
    w.writeheader()
    w.writerows(data)
