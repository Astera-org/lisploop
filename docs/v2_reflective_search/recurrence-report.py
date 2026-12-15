"""Validate the matched recurrence runs, then compare the two exposures.

Requires the four restored cycle trees and complete scores including
each name omission after pass two. Generate the probe files separately.
"""
from argparse import ArgumentParser
from collections import defaultdict
import json
from pathlib import Path
import runpy
from types import SimpleNamespace

HERE = Path(__file__).resolve().parent
READER = runpy.run_path(str(HERE / 'guidance.py'))
X5 = READER['REPORT']
RET = runpy.run_path(str(HERE / 'returns.py'))
DO = runpy.run_path(str(HERE / 'campaigns.py'))


def verify_score(t, run, checkpoint, code, extra=()):
    loc, full, req = X5['check_score'](run, checkpoint, code, t)
    entries = t['table'](loc / 'info/entries.tsv')
    keys = sorted(full)
    active = {r['name'] for r in entries if int(r['active'])}
    want = {'library', 'full', *extra}
    assert req['ablations'] == (checkpoint == 'state')
    if not req['ablations']:
        want.add('cold')
    assert set(req['arms']) == want
    if req['ablations']:
        want.update('omit-' + name for name in active)
    records = json.loads((loc / 'totals.json').read_text())
    assert sorted(x['arm'] for x in records) == sorted(want)
    arms, setup = {}, {}
    for x in records:
        k = x['arm']
        arm = loc / k
        assert t['SCORING']['verified_report'](arm) == x
        setup[k], = t['table'](arm / 'setup.tsv')
        assert t['names'](setup[k]['removed']) == active - t['names'](setup[k]['names'])
        byid = READER['read_control'](t, loc, k, keys, entries)
        assert len(t['table'](arm / 'tasks.tsv')) == len(keys)
        assert all(sum(r['verdict'] == f for r in byid.values()) == x[f] for f in ('checked', 'wrong'))
        assert all(t['total'](byid.values(), f) == x[f] for f in ('search', 'verification'))
        arms[k] = byid
    jobs = t['table'](loc / 'info/jobs.tsv')
    last = jobs[-1]
    assert len(jobs) == int(last['step']) and int(last['active']) == len(active)
    assert t['total'](jobs, 'cells') == int(last['total'])
    return SimpleNamespace(items=entries, arms=arms, setup=setup, jobs=jobs, last=last,
                           recovery=t['table'](loc / 'info/recovery.tsv'), active=active, here=loc)


def stable(rows):
    return [{k: v for k, v in r.items() if k not in ('seconds', 'wall', 'cpu', 'allocated', 'dynamic')}
            for r in rows]


def assess(t, run, folder, index, name, info):
    raw = (run / 'manifest.json').read_text()
    settings = json.loads(raw)['settings']
    fresh, code = t['SCORING']['TRAIN']['fingerprint'](SimpleNamespace(sbcl='sbcl', **settings))
    assert fresh == raw
    if 'sections' in settings:
        method = run.name.removesuffix(str(info['seed']))
        assert settings['sections'] == {'same2': 'off', 'price2': 'net', 'local2': 'gross'}[method]
    assert (settings['staged'] and settings['acquisition'] == 'roots' and settings['seed'] == info['seed']
            and settings['admission'] == 'witness-first' and settings['packed'] and settings['split']
            and settings['budget'] == 5_000_000 and settings['trial'] == 1_000_000)
    a, b = [verify_score(t, run, state, code) for state in ('pass1', 'state')]
    assert stable(a.jobs) == stable(b.jobs[:len(a.jobs)])
    assert sum(r['kind'] == 'solve' and int(r['id']) >= 61 for r in b.jobs) == 96
    assert len({r['id'] for r in b.jobs if r['kind'] == 'solve'}) == 61 + 96
    assert all(r['kind'] != 'solve' or int(r['id']) < 61 for r in a.jobs)
    b.stats = dict(run=name, hour='state')
    b.pairs, b.sources = [], {}
    for x, phase in ((a, 'pass1'), (b, 'state')):
        names = {r['name'] for r in x.items}
        semantic = t['table'](folder / (name + '-' + phase + '.tsv'))
        assert all(r['entry'] in names and int(r['active']) == int(r['entry'] in x.active) for r in semantic)
        x.hits = semantic
    items = list(RET['relevance'](t, b))
    b.omissions = items
    hits = defaultdict(set)
    for r in b.hits:
        hits[r['entry']].add((r['target'], r['kind']))
    for r in items:
        r['stream'] = int(any(y['entry'] == r['name'] and y['task'] in index for y in b.recovery))
        r['new'] = int(r['name'] not in a.active)
        r['matched'] = ','.join(sorted(pair for pair, kind in hits[r['name']] if kind == 'entry'))
    train = [r for r in b.recovery if r['task'] in index]
    assert len(train) == 96
    named = {r['entry'] for r in train if r['entry'] != 'nil'}
    wide = {r['entry'] for r in train if r['wide'] == 'checked'}
    b.train = dict(info, before=a.last['total'], after=b.last['total'], paid=int(b.last['total'])-int(a.last['total']),
                   first=len(a.active), active=len(b.active), added=len(b.active-a.active), removed=len(a.active-b.active),
                   solved=sum(r['entry'] != 'nil' for r in train), verified=sum(r['wide'] == 'checked' for r in train),
                   wrong=sum(r['wide'] == 'wrong' for r in train), unique=len(named),
                   deployed=len(named & b.active), verified_deployed=len(wide & b.active),
                   live_uses=sum(bool(x['direct']) and x['stream'] for x in items),
                   useful=sum(bool(x['gained_via_use']) and x['stream'] for x in items))
    for w in 'AB':
        for i in range(12):
            code = (w + f'{i:02d}').lower()
            labels = {entry for entry, cases in hits.items() if (code, 'entry') in cases}
            parts = {entry for entry, cases in hits.items() if (code, 'part') in cases}
            contexts = {entry for entry, cases in hits.items() if (code, 'context') in cases}
            used, needed = set(), set()
            for task, r in b.arms['full'].items():
                if r['verdict'] == 'checked':
                    for entry in labels.intersection(t['names'](r['used'])):
                        used.add(task)
                        if b.arms['omit-'+entry][task]['verdict'] != 'checked':
                            needed.add(task)
            def same(task):
                return index[task]['family'] == w and index[task]['cycle'] == i
            earlier = {r['entry'] for r in a.hits if r['target'] == code}
            b.pairs.append(dict(info, target=code, own=int(w == info['world']), before=int(bool(earlier)),
                                part=int(bool(parts)), context=int(bool(contexts)),
                                either=int(bool(parts | contexts | labels)), named=int(bool(labels)),
                                active=int(bool(labels & b.active)), called=int(bool(used)), necessary=int(bool(needed)),
                                uses=len(used), needed=len(needed), same_pair=sum(map(same, used)),
                                same_needed=sum(map(same, needed)), entries=','.join(sorted(labels))))
    return a, b


def score(t, source, treatment, ids, **kwargs):
    values = t['pair'](source, treatment, sorted(ids))
    assert values['n'] == len(ids)
    for field in ('gained', 'lost', 'newly_wrong', 'cpu', 'seconds', 'allocated'):
        del values[field]
    return dict(kwargs, before=values['checked']-values['gains']+values['losses'],
                prior_wrong=sum(source[k]['verdict'] == 'wrong' for k in ids),
                prior_paid=values['paid']+values['net_saved'], **values)


def compare(t, old, worlds, index, group):
    keys = sorted(old.arms['full'])
    for arm in ('library', 'full'):
        first = old.arms[arm]
        aligned, other = {}, {}
        for task in keys:
            w = index[task]['family']
            aligned[task] = worlds[w].arms[arm][task]
            other[task] = worlds['B' if w == 'A' else 'A'].arms[arm][task]
        for label, base, alt in [('first-own', first, aligned), ('first-other', first, other),
                                 ('other-own', other, aligned), ('cold-first', old.arms['cold'], first)]:
            meta = dict(group, arm=arm, contrast=label)
            for subset in ('all', 'transfer', 'shift', 'A', 'B', 3, 4, 5, 6):
                ids = [k for k in keys if subset in ('all', k.split('-')[0], index[k]['family'], index[k]['depth'])]
                yield score(t, base, alt, ids, sample=subset, **meta)
            if label == 'other-own':
                for j in range(12):
                    ids = [k for k in keys if index[k]['cycle'] == j]
                    yield score(t, base, alt, ids, sample='pair'+str(j), **meta)


def report(o):
    o.out.mkdir(parents=True, exist_ok=True)
    if o.pack:
        o.pack.mkdir(parents=True, exist_ok=True)
    records = defaultdict(list)
    for seed in o.seeds:
        reference, reference_data = None, None
        for kind in ('direct', 'indirect'):
            worlds = {}
            for w in 'AB':
                tree = Path(o.prefix + '-' + kind + w) / 'v2'
                t = runpy.run_path(str(tree / 'gates/x5-summary.py'))
                run = tree / 'gates/results' / (o.tag + str(seed))
                data = tree / 'gates/results/tasks/x5'
                index = json.loads((data / 'index.json').read_text())
                selected = {k: r for k, r in index.items() if not k.startswith('stream-')}
                name = f'{kind}{w}-{seed}'
                info = dict(mode=kind, seed=seed, world=w)
                a, b = assess(t, run, o.probes, index, name, info)
                if reference is None:
                    reference, reference_data = a, selected
                assert reference_data == selected and reference.items == a.items
                assert stable(reference.jobs) == stable(a.jobs)
                assert all(stable(reference.arms[k].values()) == stable(v.values()) for k, v in a.arms.items())
                worlds[w] = b
                records['training'].append(b.train)
                records['pairs'].extend(b.pairs)
                records['omissions'].extend(b.omissions)
                for row in DO['decisions'](run, b.here / 'info'):
                    records['campaigns'].append(dict(info, **row))
                if o.pack:
                    X5['pack'](run, o.pack / (name + '.tar.xz'), ['pass1', 'state'])
            records['exposure'].extend(compare(t, reference, worlds, index, dict(mode=kind, seed=seed)))
    for filename, rows in records.items():
        RET['save'](o.out / (filename + '.tsv'), rows)


if __name__ == '__main__':
    p = ArgumentParser(description=__doc__)
    p.add_argument('prefix', help='path prefix before -directA, -directB, -indirectA, -indirectB')
    p.add_argument('probes', type=Path)
    p.add_argument('out', type=Path)
    p.add_argument('--tag', default='cycle')
    p.add_argument('--seeds', type=int, nargs='+', default=[2633, 4567])
    p.add_argument('--pack', type=Path)
    report(p.parse_args())
