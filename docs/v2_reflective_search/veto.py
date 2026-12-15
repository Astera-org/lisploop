"""Re-evaluate every choice of signature and removal using the paid columns."""
from argparse import ArgumentParser
import csv
from pathlib import Path
import runpy
import sys

HERE = Path(__file__).resolve().parent
S = runpy.run_path(str(HERE / 'switch.py'))
read, rank, improves = (S[k] for k in ('LOAD', 'rank', 'improves'))


def permissions(keys, plain, bid):
    return tuple(dict.fromkeys(k for k, a, b in zip(keys, plain, bid, strict=True)
                               if rank[b[0]] < rank[a[0]]))


def result(keys, incumbent, proposal, veto):
    return tuple(x if k in veto else y for k, x, y in zip(keys, incumbent, proposal, strict=True))


def column(x, size):
    assert len(x) == size and all(0 <= c <= 1_000_000 and s in rank for s, _, c in x)
    return x


def check(keys, proposal, initial, rows):
    plain, old, current = (column(initial[k], len(keys)) for k in (':plain', ':old', ':wide'))
    bank = proposal
    num = 0
    while True:
        num += 1
        start = bank
        fixed = {}
        for op in reversed(start):
            if op not in bank:
                continue
            r = next(rows)
            assert (r[':pass'], r[':omit']) == (num, op)
            reduced = r[':without']
            assert op not in reduced and reduced == tuple(k for k in bank if k in reduced)
            alternative = column(r[':prices'], len(keys))
            bad = permissions(keys, plain, current)
            assert bad == r[':bad']
            keep = improves(result(keys, old, current, bad), result(keys, old, alternative, bad))
            assert keep == bool(r[':keep'])
            if keep:
                fixed[op] = alternative
            else:
                bank, current = reduced, alternative
        if start == bank:
            break
    last = next(rows)
    bad = permissions(keys, plain, current)
    full = result(keys, old, current, bad)
    accept = bool(bank and set(keys) - set(bad) and improves(full, plain))
    assert last[':bad'] == bad and last[':final'] == bank and bool(last[':accepted']) == accept
    assert last[':total'] == sum(x[2] for x in last[':meters'])
    for name in bank:
        again = next(rows)
        assert again[':recheck'] == name and again[':prices'] == fixed[name]
        assert improves(full, result(keys, old, column(again[':prices'], len(keys)), bad))
    verify = next(rows)
    assert verify[':fresh'] == sum(x[2] for x in verify[':meters'])
    fields = [len(proposal), num, len(bank), len(bad), int(accept), last[':total'], verify[':fresh']]
    return accept, bad, fields + S['stats'](full if accept else plain)


def audit(folder, control, seed, mode, panel='base'):
    size = {'base': 64, 'both': 256}[panel]
    title, initial, *raw = read(folder / f'veto-{seed}-{mode}')
    prior = read(control / f'panels-{seed}-{panel}')
    assert title[':seed'] == seed and title[':method'] == ':' + mode and 'disc' not in str(title[':words'])
    assert title[':archive'] == prior[0][':before']
    assert prior[-2][':plain'] == initial[':plain']
    assert set(title[':proposal']) == set(S['C']['RECORD'](prior[1][':start'])[':proposed'])
    assert len(title[':fees']) == len(title[':tags']) == len(title[':bits']) == size
    keys = S['keys']([{':bits': b} for b in title[':bits']], ':' + mode, title[':tags'])
    rest = iter(raw)
    ok, vetoes, training = check(keys, title[':proposal'], initial, rest)
    trial, *cases, end = rest
    assert trial[':transfer'] == ':' + mode
    assert len(trial[':tags']) == len(trial[':fees']) == len(cases) == 192
    if ok:
        S['keys']([{':bits': b} for b in trial[':bits']], ':' + mode, trial[':tags'])
    else:
        assert not trial[':bits'] and not any(trial[':fees'])
    enabled = 0
    for i, (c, k, fee) in enumerate(zip(cases, trial[':tags'], trial[':fees'], strict=True)):
        assert c[':id'] == i and bool(c[':enable']) == (ok and k not in vetoes)
        assert (fee >= 46 if ok else not fee) and fee <= c[':out'][2] <= 5_000_000
        enabled += int(bool(c[':enable']))
    stats = S['describe'](cases, [':out'] * len(cases), prior[-1][':scores'])
    assert end[':paid'] == sum(x[2] for x in end[':meters']) >= stats[2]
    return [seed, mode, len(set(keys)), title[':build']] + training + [enabled] + stats + [end[':paid']]


def table(folder, prior, orders, panel):
    out = csv.writer(sys.stdout, delimiter='\t', lineterminator='\n')
    out.writerow(('seed policy classes generation proposed passes survived vetoes accepted training review '
                  'fit errors panel_cost tries checked wrong search gains losses prior_both both paid').split())
    for seed in orders:
        for mode in ('types', 'words', 'shuffle'):
            out.writerow(audit(folder, prior, seed, mode, panel))


if __name__ == '__main__':
    cli = ArgumentParser()
    cli.add_argument('folder', type=Path)
    cli.add_argument('--prior', type=Path)
    cli.add_argument('--others', action='store_true')
    cli.add_argument('--panel', choices=['base', 'both'], default='base')
    opt = cli.parse_args()
    table(opt.folder, opt.prior or opt.folder.parent / 'switch',
          (7816, 4099, 7117, 8461) if opt.others else S['ORDERS'], opt.panel)
