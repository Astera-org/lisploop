"""Sweep the allowance for the same frozen grammar and workload."""
from argparse import ArgumentParser
from pathlib import Path
import csv
import runpy
import sys

HERE = Path(__file__).resolve().parent
DATA = runpy.run_path(str(HERE / 'conflicts.py'))
SCORE, read = DATA['SCORE'], DATA['read']


def table(folder, reference):
    out = csv.writer(sys.stdout, delimiter='\t', lineterminator='\n')
    out.writerow("seed divisor panel checked wrong better worse misses errors search paid".split())
    for n in DATA['ORDERS']:
        _, base = read(reference, n, 'plain')
        meta, full = read(reference, n, 'wide')
        for denominator in (4, 16, 64, 256):
            header, rows = read(folder, n, 'wide', f"quantum-{n}-{denominator}")
            assert header == meta and (denominator != 4 or full == rows)
            for size in (64, 256):
                paired = list(zip(base[:size], rows[:size], strict=True))
                gains = sum(SCORE[y[':verdict']] > SCORE[x[':verdict']] for x, y in paired)
                losses = [y for x, y in paired if SCORE[y[':verdict']] < SCORE[x[':verdict']]]
                out.writerow([n, denominator, size, sum(y[':verdict'] == ':checked' for _, y in paired),
                              sum(y[':verdict'] == ':wrong' for _, y in paired), gains, len(losses),
                              *(','.join(str(y[':id']) for y in losses if y[':verdict'] == tag)
                                for tag in (':miss', ':wrong')),
                              sum(y[':search'] for _, y in paired), sum(y[':paid'] for _, y in paired)])


if __name__ == '__main__':
    cli = ArgumentParser(description=__doc__)
    cli.add_argument('folder', type=Path)
    cli.add_argument('--prior', type=Path)
    opt = cli.parse_args()
    table(opt.folder, opt.prior or opt.folder.parent / 'conflicts')
