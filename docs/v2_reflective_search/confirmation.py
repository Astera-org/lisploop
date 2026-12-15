"""Recompute both decisions and the prices of the fixed workload."""
from argparse import ArgumentParser
from pathlib import Path
import csv
import runpy
import sys

HERE = Path(__file__).resolve().parent
S = runpy.run_path(str(HERE / 'split.py'))
load, improves = S['LOAD'], S['IMPROVES']
SCORE = {':checked': 1, ':miss': 0, ':wrong': -1}
TRIAL = 1_000_000


def comparison(x, y, cap):
    assert len(x) == len(y) and all(0 <= p <= cap for _, _, p in x + y)
    assert all(s in SCORE for s, _, _ in y)
    if any(s == ':skipped' for s, _, _ in x):
        assert any(a in SCORE and SCORE[a] < SCORE[b] for (a, *_), (b, *_) in zip(x, y))
        return False
    return improves(x, y)


def right(rows):
    return sum(s == ':checked' for s, _, _ in rows)


def misses(rows):
    return sum(s == ':wrong' for s, _, _ in rows)


def pair(base, test):
    both = [(x, y) for x, y in zip(base, test, strict=True) if x[0] == y[0] == ':checked']
    return [right(test)-len(both), right(base)-len(both), sum(x[2] for x, _ in both), sum(y[2] for _, y in both)]


def summarize(folder):
    out = csv.writer(sys.stdout, delimiter='\t', lineterminator='\n')
    out.writerow(('seed arm attempts screen_wins kept names policy words guards inverse laws directions trials training '
                  'choice cpu_us role on right_off wrong wrong_off gain loss off_common on_common prior_gain '
                  'prior_loss prior_both current_both search passive_search paid passive_paid').split())
    for seed in (4195, 6329, 1877, 6217):
        for arm in ('plain', 'plain-check', 'pairs', 'pairs-check'):
            yes = arm.endswith('-check')
            header, *jobs, model, screen, verify, follow = load(folder / f'confirmation-{seed}-{arm}')
            assert header[':seed'] == seed and header[':protocol'] == ':' + arm
            assert bool(header[':packed']) == arm.startswith('pairs')
            assert bool(header[':ratify']) == yes
            assert sum(c for _, _, c in model[':jobs']) == model[':paid']
            assert sum(n for _, n, _ in model[':jobs']) == model[':steps']
            assert set(model[':active']) == set(model[':general'] + model[':witness'])
            passed = kept = work = 0
            for decision in jobs:
                x, y = decision[':after'], decision[':before']
                work += decision[':work']
                assert len(x) == len(y) == (88 if yes else 24)
                win = comparison(x[:24], y[:24], TRIAL)
                passed += win
                if yes:
                    if win:
                        win = comparison(x[24:], y[24:], 5*TRIAL)
                    else:
                        assert all((s, p) == (':skipped', 0) for s, _, p in x[24:])
                assert win == bool(decision[':keep'])
                kept += win
            assert [x[':set'] for x in (screen, verify, follow)] == [':screen', ':deployment', ':stream']
            if model[':price']:
                assert model[':price'] == screen[':on'] + (verify[':on'] if yes else ())
            marks = (model[':general'], model[':witness'], model[':archive'], model[':solved'])
            if not yes:
                reference, previous = marks, (screen, verify, follow)
            assert reference == marks
            for i, (panel, n, cap) in enumerate(zip((screen, verify, follow), (24, 64, 192), (TRIAL, 5*TRIAL, 5*TRIAL))):
                x, y = panel[':on'], panel[':off']
                assert len(x) == len(y) == n and all(0 <= p <= cap and s in SCORE for s, _, p in x+y)
                assert previous[i][':off'] == y
                if yes and i == 1:
                    assert x == y or improves(x, y)
                out.writerow([seed, arm, len(jobs), passed, kept, len(model[':active']), model[':policy'],
                              int(bool(model[':words'])), model[':guards'], model[':inverse'], model[':laws'],
                              model[':directions'], model[':trials'], model[':paid'], work, model[':cpu-us'],
                              panel[':set'][1:], right(x), right(y), misses(x), misses(y), *pair(y,x),
                              *pair(previous[i][':on'], x), sum(t[2] for t in x), sum(t[2] for t in y),
                              panel[':guided'], panel[':passive']])


if __name__ == '__main__':
    ap = ArgumentParser(description=__doc__)
    ap.add_argument('folder', type=Path)
    summarize(ap.parse_args().folder)
