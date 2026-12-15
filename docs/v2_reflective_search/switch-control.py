"""Permute the learned decision, preserving the exact number of uses out of sample."""
from argparse import ArgumentParser
import csv
from pathlib import Path
import runpy
import sys

import numpy as np

S = runpy.run_path(str(Path(__file__).with_name('switch.py')))
DRAWS = 10_000


def ranks():
    rng = np.random.default_rng(77053219)
    for i in range(2):
        # Independent across the two datasets. Each order encounters
        # exactly the same tasks as its partner, at the same positions.
        u = rng.random((DRAWS, 192))
        assert all(len(set(row)) == 192 for row in u)
        yield u


def assignment(priority, group, choices):
    samples = np.zeros_like(priority, dtype=bool)
    for g in np.unique(group):
        ids = np.flatnonzero(group == g)
        kept = sum(choices[ids])
        if kept == 0:
            continue
        if kept == len(ids):
            samples[:, ids] = True
        else:
            values = priority[:, ids]
            edge = np.partition(values, kept - 1, axis=1)[:, kept - 1]
            samples[:, ids] = values <= edge[:, None]
        assert (samples[:, ids].sum(axis=1) == kept).all()
    return samples


def vector(column):
    return np.array([[s == ':checked', s == ':wrong', p] for s, _, p in column], dtype=np.int64)


def experiment(data, priorities, size, name, method, control):
    samples = np.zeros((DRAWS, 3), dtype=np.int64)
    seen = np.zeros(3, dtype=np.int64)
    total = 0
    for i, records in enumerate(data):
        cases = records[264:456]
        test, = [r for r in records[456:-1] if (r[':evaluation'], r[':signature'], r[':method'])
                 == (size, ':' + name, ':' + method)]
        assert test[':ok']
        choose = np.array(list(map(bool, test[':flags'])))
        total += int(sum(choose))
        group = np.array([x[':bits'] & 63 if control == 'type' else 0 for x in cases])
        permuted = assignment(priorities[i // 2], group, choose)
        off, on = (vector([x[tag] for x in cases]) for tag in (':old', ':bid'))
        seen += off.sum(axis=0) + choose @ (on - off)
        samples += off.sum(axis=0) + permuted @ (on - off)
    out = [size, name, method, control, total]
    for k, sign in enumerate((1, -1, -1)):
        lo, hi = np.quantile(samples[:, k], [.025, .975])
        count = np.sum(sign * samples[:, k] >= sign * seen[k])
        out += [seen[k], round(samples[:, k].mean(), 3), int(round(lo)), int(round(hi)), count]
    return out


def table(folder):
    out = csv.writer(sys.stdout, delimiter='\t', lineterminator='\n')
    out.writerow(['size', 'signature', 'method', 'control', 'uses'] + [
        f'{name}_{k}' for name in ('checked', 'wrong', 'work') for k in ('observed', 'mean', 'low', 'high', 'as_good')])
    orders = [4195, 6329, 1877, 6217]
    data = [S['LOAD'](folder / f'switch-{n}-wide') for n in orders]
    u = list(ranks())
    for idx in (0, 2):
        a, b = data[idx][264:456], data[idx+1][264:456]
        assert [x[':cold'] for x in a] == [x[':cold'] for x in b]
        assert [x[':bits'] & 63 for x in a] == [x[':bits'] & 63 for x in b]
    for size in (64, 256):
        for name in ('types', 'words'):
            for method in ('exclude', 'include'):
                for control in (('all', 'type') if name == 'words' else ('all',)):
                    out.writerow(experiment(data, u, size, name, method, control))


if __name__ == '__main__':
    cli = ArgumentParser()
    cli.add_argument('folder', type=Path)
    table(cli.parse_args().folder)
