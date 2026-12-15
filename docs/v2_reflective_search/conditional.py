"""Reprice decisions, recovery of exact previous outcomes, and final removal tests."""
from argparse import ArgumentParser
from collections import Counter
import csv
from pathlib import Path
import runpy
import sys

HERE = Path(__file__).resolve().parent
P = runpy.run_path(str(HERE / 'panels.py'))
LOAD, parse, improves = P['LOAD'], P['RECORD'], P['improves']
rank = {':checked': 1, ':miss': 0, ':wrong': -1}


def flatten(parts):
    return tuple(x for values in parts for x in values)


def adverse(x, y):
    return any(rank[a[0]] < rank[b[0]] for a, b in zip(x, y, strict=True))


def roll(keys, values):
    blocks = {tag: iter(part) for tag, part in zip(dict.fromkeys(keys), values, strict=True)}
    output = tuple(next(blocks[tag]) for tag in keys)
    assert not any(list(b) for b in blocks.values())
    return output


def check_plan(rows, mode, n):
    before = rows[0]
    keys = before[':keys']
    assert len(keys) == n
    groups = parse(before[':bid'])[':groups']
    choices, bad, saved = [], 0, 0
    for x in rows[1:]:
        if ':edit' not in x:
            continue
        adding = bool(x[':add'])
        if adding:
            choices.append(x[':edit'])
        old, new, flags = [], [], []
        for form in x[':groups']:
            region = parse(form)
            a, b = region[':with'], region[':without']
            if region[':same']:
                assert a == b
            offer = (not region[':same']) and (improves(a, b) if mode == "local" else not adverse(a, b))
            assert bool(region[':enable']) == offer
            old.extend(b)
            new.extend(a if offer else b)
            flags.append((bool(region[':same']), offer, adverse(a, b)))
        assert len(old) == len(new) == n
        assert all(0 <= v <= 1_000_000 for s, _, v in old + new)
        keep = improves(new, old)
        assert bool(x[':keep']) == keep
        assert bool(x[':changed']) == any(not same and ((enable and keep) == adding)
                                          for same, enable, _ in flags)
        if any(worse for _, _, worse in flags):
            bad += 1
            saved += keep
    assert tuple(choices) == groups
    return bad, saved


def audit(path, prior, seed, case, mode):
    rows = LOAD(path / f'conditional-{seed}-{case}-{mode}')
    header, *events, result = rows
    n = 64 if case == 'base' else 256
    base = LOAD(prior / f'panels-{seed}-{case}')
    assert (header[':seed'], header[':arm'], header[':panel']) == (seed, ':' + mode, n)
    assert header[':before'] == base[0][':before'] and header[':bid'] == base[1][':start']
    bad, saved = check_plan(rows, mode, n)
    price, = (x for x in events if ':sweeps' in x)
    omits = [x for x in events if ':omit' in x]
    status = events[-193]
    keys = header[':keys']
    full = roll(keys, status[':checked'])
    plain = roll(keys, header[':plain'])
    names = status[':active']
    assert plain == base[-2][':plain']
    assert tuple(r[':omit'] for r in omits) == names
    assert bool(names) == improves(full, plain)
    for row in omits:
        assert improves(full, roll(keys, row[':without']))
    sizes = dict(zip(dict.fromkeys(keys), map(len, status[':scopes']), strict=True))
    if names:
        assert sorted(set(flatten(status[':scopes']))) == sorted(names)
    else:
        full = plain
        sizes.clear()
    stream = events[-192:]
    reference = base[-1][':scores']
    scores = tuple(x[':score'] for x in stream)
    assert [x[':id'] for x in stream] == list(range(192))
    assert all(x[':size'] == sizes.get(x[':key'], 0) for x in stream)
    assert all(0 <= v <= 5_000_000 for s, _, v in scores)
    if mode == 'flat':
        assert names == base[-2][':active'] and full == base[-2][':full'] and scores == reference
    for row, field in ((price, ':fees'), (result, ':paid')):
        assert sum(v for k, _, v in row[':meters']) == row[field]
    both = [(x, y) for x, y in zip(reference, scores, strict=True) if x[0] == y[0] == ':checked']

    def count(values, outcome=':checked'):
        return sum(s == outcome for s, _, _ in values)

    data = [seed, n, mode, len(names), sum(t[':size'] for t in stream), len(omits), price[':sweeps'],
            bad, saved, count(plain), count(plain, ':wrong'), count(full), count(full, ':wrong'),
            price[':fees'], price[':cpu-us'], status[':recheck'], count(scores), count(scores, ':wrong'),
            count(scores) - len(both), count(reference) - len(both),
            sum(x[2] for x, y in both), sum(y[2] for x, y in both),
            sum(x[2] for x in scores), result[':paid']]
    return data, (Counter(keys), Counter(x[':key'] for x in stream))


def table(folder, prior):
    out = csv.writer(sys.stdout, delimiter='\t', lineterminator='\n')
    out.writerow(('seed panel mode names exposures verified sweeps conflict survived plain plain_wrong '
                  'selected selected_wrong training cpu_us recheck checked wrong gain loss '
                  'prior_both both search paid').split())
    for n in P['ORDERS']:
        for case in ('base', 'both'):
            for mode in ('flat', 'typed', 'local', 'permute'):
                row, balance = audit(folder, prior, n, case, mode)
                if mode == 'typed':
                    wanted = balance
                if mode in ('local', 'permute'):
                    assert balance == wanted
                out.writerow(row)


if __name__ == '__main__':
    cli = ArgumentParser(description=__doc__)
    cli.add_argument('folder', type=Path)
    cli.add_argument('--prior', type=Path)
    opt = cli.parse_args()
    table(opt.folder, opt.prior or opt.folder.parent / 'panels')
