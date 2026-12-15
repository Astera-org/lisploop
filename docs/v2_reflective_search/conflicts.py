"""Separate terminal counterexamples from budget-induced losses."""
from argparse import ArgumentParser
from collections import Counter
import csv
from pathlib import Path
import runpy
import sys

HERE = Path(__file__).resolve().parent
PANELS = runpy.run_path(str(HERE / 'panels.py'))
LOAD, RECORD, ORDERS = (PANELS[k] for k in ('LOAD', 'RECORD', 'ORDERS'))
SCORE = {':wrong': -1, ':miss': 0, ':checked': 1}


def read(folder, order, arm, stem=None):
    header, *rows, end = LOAD(folder / (stem or f"conflicts-{order}-{arm}"))
    assert header[':seed'] == order and header[':method'] == ':' + arm
    assert [x[':id'] for x in rows] == list(range(256))
    for x in rows:
        assert set(x[':calls']) <= set(header[':bank'])
        assert x[':search'] <= 1_000_000 and x[':paid'] >= x[':search']
        assert bool(x[':program']) == (x[':verdict'] != ':miss') == (x[':status'] == ':solved')
    bill = {k: n for k, _, n in end[':items']}
    assert sum(bill.values()) == end[':total'] and bill[':trial'] == sum(x[':paid'] for x in rows)
    return header, rows


def vetoes(changes, mode):
    counts = Counter()
    for x in changes:
        if x.get(':mode') != ':' + mode:
            continue
        counts['tested'] += 1
        if x[':keep']:
            counts['kept'] += 1
            continue
        gain, last = False, 0
        for (new, _, _), (old, _, _) in zip(x[':trials-with'], x[':trials-without'], strict=True):
            if new != ':skipped':
                gain |= SCORE[new] > SCORE[old]
                if SCORE[new] < SCORE[old]:
                    last = 1 if new == ':wrong' else 2
        tag = ('price', 'bad', 'lost')[last]
        counts[tag] += 1
        if gain:
            counts['with_gain'] += 1
    return [counts[k] for k in ('tested', 'kept', 'bad', 'lost', 'price', 'with_gain')]


def table(folder, panels, detail=False):
    out = csv.writer(sys.stdout, delimiter='\t', lineterminator='\n')
    counts = 'tests kept wrong lost no_price saw_gain'.split()
    if detail:
        out.writerow('seed view case before current previous_work work winner calls program'.split())
    else:
        out.writerow('seed panel view names checked errors gains worse wrong_loss lost_to_miss terminal_use'.split()
                     + [f'{k}_{a}' for k in ('add', 'review') for a in counts])
    for seed in ORDERS:
        header, plain = read(folder, seed, 'plain')
        arms = {k: read(folder, seed, k) for k in ('wide', 'roots')}
        for key, n in [('base', 64), ('both', 256)]:
            old, init, *decisions, finish, tx, review, later = LOAD(panels / f'panels-{seed}-{key}')
            assert old[':before'] == header[':initial']
            assert tuple((r[':verdict'], '.', r[':search']) for r in plain[:n]) == review[':plain']
            assert RECORD(init[':start'])[':proposed'] == arms['wide'][0][':bank']
            for view, (h, rows) in arms.items():
                assert h[':initial'] == header[':initial']
                pairs = list(zip(plain[:n], rows[:n], strict=True))
                worse = [(x, y) for x, y in pairs if SCORE[y[':verdict']] < SCORE[x[':verdict']]]
                if detail and n == 256:
                    for x, y in worse:
                        out.writerow([seed, view, y[':id'], x[':verdict'], y[':verdict'], x[':search'], y[':search'],
                                      y[':winner'], ','.join(y[':calls']), y[':program']])
                if not detail:
                    out.writerow([seed, n, view, len(h[':bank']), sum(y[':verdict'] == ':checked' for _, y in pairs),
                                  sum(y[':verdict'] == ':wrong' for _, y in pairs),
                                  sum(SCORE[y[':verdict']] > SCORE[x[':verdict']] for x, y in pairs),
                                  len(worse), sum(y[':verdict'] == ':wrong' for _, y in worse),
                                  sum(y[':verdict'] == ':miss' for _, y in worse),
                                  sum(bool(y[':calls']) for _, y in worse)] +
                                 (vetoes(decisions, 'groups') + vetoes(decisions, 'final')
                                  if view == 'wide' else [''] * 12))


if __name__ == '__main__':
    ap = ArgumentParser(description=__doc__)
    ap.add_argument('folder', type=Path)
    ap.add_argument('--panels', type=Path)
    ap.add_argument('--detail', action='store_true')
    args = ap.parse_args()
    table(args.folder, args.panels or args.folder.parent / 'panels', args.detail)
