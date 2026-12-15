"""Independently evaluate the guard for a whole grammar against the priced columns."""
from argparse import ArgumentParser
from collections import Counter
import csv
from pathlib import Path
import runpy
import sys

HERE = Path(__file__).resolve().parent
C = runpy.run_path(str(HERE / 'conflicts.py'))
LOAD, ORDERS, rank = (C[k] for k in ('LOAD', 'ORDERS', 'SCORE'))
improves = C['PANELS']['improves']
FLAGS = 'ret_int ret_bool ret_seq has_seq two_seqs has_int'.split() + [None] * 6 + [
    f'w{i}-{field}' for i in range(6) for field in ('same', 'nonzero', 'conserved')]


def decision(expr, key):
    if expr in (':on', 'true', 't'):
        return True
    if expr in (':off', 'false', ()):
        return False
    if isinstance(expr, str):
        return bool(key & (1 << FLAGS.index(expr)))
    op, *args = expr
    parts = [decision(x, key) for x in args]
    if op == 'both':
        return all(parts)
    if op == 'either':
        return any(parts)
    if op == 'not_b':
        return not parts[0]
    if op == '=':
        return parts[0] == parts[1]
    if op == 'if':
        return parts[1] if parts[0] else parts[2]
    raise ValueError(op)


def verify(rows, bill, cap):
    assert [x[':id'] for x in rows] == list(range(len(rows)))
    assert sum(x[':paid'] for x in rows) == bill
    for x in rows:
        fee = x[':fee']
        a, b, c = (x[k] for k in (':cold', ':old', ':bid'))
        assert all(0 <= r[2] <= cap and r[0] in rank for r in (a, b, c))
        assert 46 <= fee <= min(b[2], c[2]) and x[':paid'] >= a[2] + b[2] + c[2] - fee
        assert 0 <= x[':bits'] < 2**30 and not (x[':bits'] & 0xfc0)


def keys(rows, name, observed):
    features = tuple(x[':bits'] for x in rows)
    if name == ':types':
        assert observed == tuple(k & 63 for k in features)
    elif name == ':words':
        assert observed == features
    else:
        assert name == ':shuffle' and Counter(features) == Counter(observed)
    return observed


def config(fit, test, all_fit, all_test):
    n, name, method = test[':evaluation'], test[':signature'], test[':method']
    assert name == fit[':signature'] and n == fit[':size']
    sample = all_fit[:n]
    old = tuple(x[':cold'] for x in sample)
    profile = keys(sample, name, fit[':keys'])
    challenge = keys(all_test, name, test[':bits'])
    changes = [rank[x[':bid'][0]] - rank[x[':cold'][0]] for x in sample]
    bad = {k for k, d in zip(profile, changes, strict=True) if d < 0}
    good = {k for k, d in zip(profile, changes, strict=True) if d > 0} - bad
    assert good == set(fit[':pos']) and bad == set(fit[':neg'])
    expr = fit[':rule']
    if expr != ':off':
        assert all(decision(expr, k) for k in good)
        assert not any(decision(expr, k) for k in bad)

    def select(k):
        if method == ':exclude':
            return k not in bad
        if method == ':include':
            return k in good
        assert method == ':solve'
        return decision(expr, k)

    assert list(map(bool, test[':flags'])) == list(map(select, challenge))
    priced = tuple(x[':bid' if select(k) else ':old'] for x, k in zip(sample, profile, strict=True))
    accept = any(map(select, profile)) and improves(priced, old)
    assert accept == bool(test[':ok'])
    path = [':bid' if select(k) else ':old' for k in challenge] if accept else [':cold'] * len(all_test)
    return [n, name[1:], method[1:], len(set(profile)), len(good), len(bad), fit[':meta'],
            int(accept), sum(x == ':bid' for x in path)], (priced if accept else old), path


def stats(trials):
    return [sum(x[0] == k for x in trials) for k in (':checked', ':wrong')] + [sum(x[2] for x in trials)]


def describe(rows, path, baseline):
    current = [x[k] for x, k in zip(rows, path, strict=True)]
    matched = [(x, y) for x, y in zip(baseline, current, strict=True) if x[0] == y[0] == ':checked']
    return stats(current) + [stats(current)[0] - len(matched), stats(baseline)[0] - len(matched),
                             sum(x[2] for x, _ in matched), sum(y[2] for _, y in matched)]


def table(folder):
    out = csv.writer(sys.stdout, delimiter='\t', lineterminator='\n')
    out.writerow(('seed size signature method keys positive veto meta accepted tries fit_checked fit_wrong fit_search '
                  'checked wrong search gain lost prior_both both build price_all review').split())
    for seed in ORDERS:
        data = LOAD(folder / f'switch-{seed}-wide')
        header, train, fits, fees = data[0], data[1:257], data[257:263], data[263]
        later, tests, end = data[264:456], data[456:-1], data[-1]
        assert len(tests) == 18 and header[':seed'] == seed and header[':words']
        assert len(header[':proposal']) == len(set(header[':proposal']))
        verify(train, fees[':training'], 1_000_000)
        verify(later, end[':test'], 5_000_000)
        for cost, label in ((fees, ':training'), (end, ':test')):
            assert cost[label] == sum(x[2] for x in cost[':meters'])
        forms = {(x[':size'], x[':signature']): x for x in fits}
        assert len(forms) == 6 and len({(x[':evaluation'], x[':signature'], x[':method']) for x in tests}) == 18
        prices = [header[':build'], fees[':training'], end[':test']]
        for n, panel in [(64, 'base'), (256, 'both')]:
            prior, init, *edits, finish, tx, review, test = LOAD(folder / f'panels-{seed}-{panel}')
            assert prior[':before'] == header[':start'] and prior[':seed'] == seed
            assert set(C['RECORD'](init[':start'])[':proposed']) == set(header[':proposal'])
            assert tuple(x[':cold'] for x in train[:n]) == review[':plain']
            C['PANELS']['SPLIT']['audit_path']([sum(row.items(), ()) for row in edits], size=n)
            assert review[':active'] == finish[':active']
            assert (not finish[':active'] and review[':full'] == review[':plain']) or improves(review[':full'], review[':plain'])
            assert tuple(a[0] for a in review[':minus']) == finish[':active']
            assert all(improves(review[':full'], alt) for _, *alt in review[':minus'])
            ref = test[':scores']
            assert len(ref) == 192 and all(x[2] <= 5_000_000 for x in ref)
            for k in (':cold', ':old', ':bid'):
                counts = [seed, n, 'control', k[1:], 0, 0, 0, 0, '-', 192 if k == ':bid' else 0]
                out.writerow(counts + stats([x[k] for x in train[:n]]) +
                             describe(later, [k] * 192, ref) + prices)
            for test in tests:
                if test[':evaluation'] == n:
                    fields, selected, path = config(forms[n, test[':signature']], test, train, later)
                    out.writerow([seed] + fields + stats(selected) + describe(later, path, ref) + prices)


if __name__ == '__main__':
    cli = ArgumentParser()
    cli.add_argument('folder', type=Path)
    table(cli.parse_args().folder)
