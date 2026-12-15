"""Pair X5 releases by seed, expression and distribution, including known restart costs.

The operating cost is search plus candidate verification. The independent
judge and diagnostic variants are accounted separately. Use after x5-reports.
"""
import argparse
from collections import defaultdict
import contextlib
import csv
import io
import json
import math
from pathlib import Path
import runpy
from types import SimpleNamespace


HERE = Path(__file__).resolve().parent
X5 = runpy.run_path(str(HERE / 'x5-reports.py'))
recover = runpy.run_path(str(HERE / 'recovery.py'))['verify']


def save(path, rows):
    with path.open('w') as f:
        w = csv.DictWriter(f, fieldnames=list(rows[0]), delimiter='\t', lineterminator='\n')
        w.writeheader()
        w.writerows(rows)


def resumed(folder, run):
    seen = set()
    for log in sorted(folder.glob(run.name + '-recovery*.tar.xz')):
        text = io.StringIO()
        with contextlib.redirect_stdout(text):
            recover(log, run)
        name, step, jobs, extra, cells, elapsed, reloaded, time = text.getvalue().split()
        assert name == run.name and step not in seen
        seen.add(step)
        yield dict(run=name, checkpoint=int(step), agenda_s=float(time.removesuffix('s')), replayed=int(jobs),
                   incomplete_bytes=int(extra), cells=int(cells), seconds=float(elapsed), reload=int(reloaded))


def snapshot(t, run, k, restarts):
    raw = (run / 'manifest.json').read_text()
    args = json.loads(raw)['settings']
    fresh, code = t['SCORING']['TRAIN']['fingerprint'](SimpleNamespace(sbcl='sbcl', **args))
    assert raw == fresh
    key = f'h{k:02}'
    location, _, spec = X5['check_score'](run, key, code, t)
    _, items, choices, setup = t['load_score'](location)
    assert spec['ablations'] and not spec['diagnostic']
    stream = t['table'](location / 'info/jobs.tsv')
    last = stream[-1]
    assert len(stream) == int(last['step'])
    assert sum(int(x['cells']) for x in stream) == int(last['total'])
    interruptions = [e for e in restarts if e['checkpoint'] < len(stream)]
    partial = sum(e['cells'] + e['reload'] for e in interruptions)
    stats = dict(run=run.name, hour=k, seed=args['seed'], work=int(last['total']),
                 restarts=len(interruptions), extra_known=partial,
                 restore=int(setup['full']['restore-cells']), steps=len(stream),
                 solutions=int(last['solved']), definitions=len(items), active=int(last['active']))
    return SimpleNamespace(stats=stats, arms=choices, setup=setup, stream=stream, items=items,
                           inputs=spec['inputs'], opts=args, here=location)


def initial_stream(t, x, index):
    """One sample per new stream task. A later success never counts on that first try."""
    rows = t['table'](x.here / 'info/recovery.tsv')
    stream = {k for k in index if k.startswith('stream-')}
    assert len(rows) == 61 + len(stream) and {r['task'] for r in rows[61:]} == stream
    first, by_id = {}, defaultdict(list)
    for event in x.stream:
        if event['kind'] == 'solve' and int(event['id']) >= 61:
            j = int(event['id'])
            first.setdefault(j, event)
            by_id[j].append(event)
    for j, attempts in by_id.items():
        hits = [r['learned'] for r in attempts if r['learned'] != 'nil']
        assert hits == ([] if rows[j]['entry'] == 'nil' else [rows[j]['entry']])
    for s in range(0, len(first), 500):
        batch = list(first)[s:s+500]
        for tag in ['all'] + sorted({index[rows[j]['task']]['depth'] for j in batch}):
            ids = [j for j in batch if tag == 'all' or index[rows[j]['task']]['depth'] == tag]
            own = [first[j] for j in ids]
            hits = [j for j in ids if first[j]['learned'] != 'nil']
            checked = [j for j in hits if rows[j]['wide'] == 'checked']
            assert all(int(r['budget']) == 5_000_000 for r in own)
            assert all(rows[j]['wide'] in ('checked', 'wrong') for j in hits)
            yield dict(run=x.stats['run'], hour=x.stats['hour'], start=s, end=s+len(batch),
                       depth=tag, n=len(ids), accepted=len(hits), checked=len(checked),
                       wrong=len(hits)-len(checked), work=t['total'](own, 'cells'),
                       solve=t['total'](own, 'solve'), oracle=t['total'](own, 'oracle'),
                       refutations=t['total'](own, 'added'),
                       on_checked=sum(int(first[j]['cells']) for j in checked),
                       revisits=sum(len(by_id[j])-1 for j in ids),
                       revisit_work=sum(int(y['cells']) for j in ids for y in by_id[j][1:]),
                       final_checked=sum(rows[j]['wide'] == 'checked' for j in ids),
                       final_wrong=sum(rows[j]['wide'] == 'wrong' for j in ids))


def relevance(t, x):
    """One row per individual omission, including every dependent name."""
    baseline = x.arms['full']
    keys = sorted(baseline)
    usage = {k: t['names'](r['used']) for k, r in baseline.items()}
    for entry in x.items:
        if not int(entry['active']):
            continue
        name = entry['name']
        arm = 'omit-' + name
        omit = x.arms[arm]
        removed = t['names'](x.setup[arm]['removed'])
        assert name in removed and all(not removed & t['names'](r['used']) for r in omit.values())
        # Give a name credit only on its own incremental comparison.
        stats = t['pair'](omit, baseline, keys)
        used = [k for k in keys if baseline[k]['verdict'] == 'checked' and name in usage[k]]
        dependent = [k for k in keys if baseline[k]['verdict'] == 'checked' and removed & usage[k]]
        def score(v):
            return {'checked': 1, 'miss': 0, 'wrong': -1}[v['verdict']]
        changes = [score(baseline[k]) - score(omit[k]) for k in keys]
        helps = min(changes) >= 0 and (max(changes) > 0 or (
            stats['saved'] > 0 and stats['common_base'] > stats['common_arm']))
        yield dict(run=x.stats['run'], hour=x.stats['hour'], name=name, born=entry['hour'],
                   general=entry['general'], witness=entry['witness'], removed=x.setup[arm]['removed'],
                   direct=len(used), any_use=len(dependent),
                   gained_via_use=sum(omit[k]['verdict'] != 'checked' for k in dependent),
                   gain=stats['gains'], loss=stats['losses'], new_wrong=stats['new_wrong'],
                   fixed_wrong=sum(omit[k]['verdict'] == 'wrong' != baseline[k]['verdict'] for k in keys),
                   saved=stats['saved'], paid_saved=stats['net_saved'],
                   strict_on_test=int(helps), rebuild=int(x.setup[arm]['vocab-cells']))


def compare(t, a, left, b, right, sample):
    before = a.arms[left]
    after = b.arms[right]
    assert a.stats['seed'] == b.stats['seed'] and a.inputs == b.inputs and before.keys() == after.keys()
    delta = t['pair'](before, after, sorted(before))
    bounds = t['paired_uncertainty'](before, after, sample)
    def investment(x, arm):
        return 0 if arm == 'cold' else x.stats['work'] + x.stats['restore'] + x.stats['extra_known']
    start = investment(b, right) - investment(a, left)
    saved = delta['net_saved']
    n_sets = math.ceil(start / saved) if saved > 0 and start >= 0 else ''
    both = delta['gains'] >= delta['losses'] and delta['wrong'] <= sum(v['verdict'] == 'wrong' for v in before.values())
    fields = 'checked wrong gains losses new_wrong common_ratio search saved paid net_saved cpu seconds'.split()
    return dict(before=a.stats['run'], h0=a.stats['hour'], left=left, after=b.stats['run'],
                h1=b.stats['hour'], right=right, **{k: delta[k] for k in fields}, **bounds,
                qualified=int(both), known_extra=start, known_net_once=saved-start,
                workloads=n_sets, plausible_workloads=n_sets if both and bounds['net_saved_low'] > 0 else '')


def report(o):
    t = runpy.run_path(str(o.kernel / 'gates/x5-summary.py'))
    index = json.loads((t['SCORING']['DATA'] / 'index.json').read_text())
    snapshots, totals, comparisons, entries, exposure, interruptions = {}, [], [], [], [], []
    for label in o.runs:
        run = o.kernel / 'gates/results' / label
        restarts = list(resumed(o.evidence, run))
        interruptions += restarts
        for k in sorted({1, o.last}):
            x = snapshot(t, run, k, restarts)
            snapshots[label, k] = x
            totals.append(x.stats)
            entries.extend(relevance(t, x))
            exposure.extend(initial_stream(t, x, index))
    sample = t['clusters'](sorted(next(iter(snapshots.values())).arms['full']), index)
    points = {}
    for (_, k), x in snapshots.items():
        variant = x.stats['run'].removesuffix(str(x.stats['seed']))
        points[variant, x.stats['seed'], k] = x
        for a, b in [('cold', 'full'), ('cold', 'library'), ('library', 'full')]:
            comparisons.append(compare(t, x, a, x, b, sample))
        if k > 1:
            for a in ('library', 'full'):
                comparisons.append(compare(t, snapshots[x.stats['run'], 1], a, x, a, sample))
    for link in o.contrasts:
        source, dest = link.split('/')
        for (v, seed, k), x in points.items():
            if v == source:
                y = points[dest, seed, k]
                for a in ('cold', 'library', 'full'):
                    comparisons.append(compare(t, x, a, y, a, sample))
    o.out.mkdir(exist_ok=True, parents=True)
    for name, data in [('snapshots', totals), ('returns', comparisons), ('margins', entries),
                       ('exposures', exposure), ('restarts', interruptions)]:
        if data:
            save(o.out / (name+'.tsv'), data)


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('kernel', type=Path)
    cli.add_argument('out', type=Path)
    cli.add_argument('runs', nargs='+')
    cli.add_argument('--last', type=int, default=10, choices=(1,10))
    cli.add_argument('--evidence', type=Path, default=HERE / 'results/x5')
    cli.add_argument('--contrasts', nargs='*', default=[])
    report(cli.parse_args())
