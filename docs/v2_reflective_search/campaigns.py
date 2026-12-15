"""Audit searches and ablations from the committed prefix at an X5 checkpoint."""
from argparse import ArgumentParser
from collections import Counter
from csv import DictReader, DictWriter
from pathlib import Path
import runpy
import sys

ROOT = Path(__file__).resolve().parent
S = runpy.run_path(str(ROOT / 'split.py'))
improves = S['IMPROVES']
record = S['RECORD']
properties = runpy.run_path(str(ROOT / 'partition.py'))['properties']
rank = {':miss':0, ':checked':1, ':wrong':-1}
fields = ('tickets paid proposed later groups grouped checks incumbent new positive cost_only tempting '
          'conflict hurt flat exact skipped singles single_wins on_new final_pass joint_wins behind healthy untested entire added later_added removed size '
          'start_ok start_err end_ok end_err saved').split()


def classify(d):
    """Classify the two measurements, never infer an unrun price or verdict."""
    adding = d[':mode'] in (':groups', ':single', ':probe')
    with_op, without = d[':trials-with'], d[':trials-without']
    old = bool(d[':incumbent'])
    a = S['audit_vector'](with_op, d[':with'], 1_000_000)
    b = S['audit_vector'](without, d[':without'], 1_000_000)
    assert len(with_op) == len(without) == 64
    assert not (a and b) and not (old and adding)
    delta = [rank[r] - rank[s] for (r, *_), (s, *_) in zip(with_op, without)
             if r != ':skipped' and s != ':skipped']
    if a or b:
        assert (adding and a and min(delta) < 0) or (old and b and max(delta) > 0)
    if old:
        keep = b or not all(improves(without[i:i+32], with_op[i:i+32]) for i in (0,32))
        reason = 'incumbent'
    else:
        keep = not (a or b) and (d[':mode'] != ':probe' or d[':uses'] > 0) and improves(with_op, without)
        if keep:
            reason = 'positive' if max(delta) > 0 else 'cost_only'
        elif min(delta) < 0:
            reason = 'conflict' if max(delta) > 0 else 'hurt'
        else:
            reason = 'exact' if with_op == without else 'flat'
    assert bool(keep) == bool(d[':keep'])
    return reason, a+b


def readtable(path):
    with path.open() as f:
        return list(DictReader(f, delimiter='\t'))


def decisions(run, info):
    entries = readtable(info / 'entries.tsv')
    birth = {e['name']: int(e['hour']) for e in entries}
    jobs = readtable(info / 'jobs.tsv')
    work = None
    views = {}
    with (run / 'events.sexp').open() as src:
        for step, job in enumerate(jobs, start=1):
            line = next(src)
            assert line.startswith(f'(:step {step} :job :{job["kind"]} ')
            if job['kind'] not in ('campaign','ablate'):
                continue
            event = properties(line)
            d = record(event[':details'])
            assert event[':step'] == int(job['step']) and event[':work'] == int(job['cells'])
            if job['kind'] == 'campaign':
                assert work is None
                proposed = set(d[':proposed'])
                tested = set()
                promising = set()
                channel = d[':channel']
                start = step
                a = record(d[':initial'])
                work = Counter(proposed=len(proposed), later=sum(birth[x] > 1 for x in proposed),
                               groups=len(d.get(':groups', ())), start_ok=a[':right'], start_err=a[':wrong'])
                grouped = {nm for group in d.get(':groups', ()) for nm in group if nm in proposed}
                work['grouped'] = len(grouped)
            work.update(tickets=1, paid=event[':work'])
            if ':keep' in d:
                reason, skips = classify(d)
                work.update(checks=1, skipped=skips)
                work[reason] += 1
                if reason != 'incumbent':
                    work['new'] += 1
                    names = d[':name'] if isinstance(d[':name'], tuple) else (d[':name'],)
                    affected = proposed.intersection(names)
                    tested.update(affected)
                    adding = d[':mode'] in (':single', ':groups', ':probe')
                    work.update(singles=int(adding), final_pass=int(d[':mode'] == ':final'))
                    if d[':keep']:
                        promising.update(affected)
                        if adding:
                            work.update(single_wins=1, on_new=int(any(birth[n]>1 for n in affected)))
                        elif d[':mode'] == ':joint':
                            w = record(d[':with'])
                            worse = w[':right'] < a[':right'] or w[':wrong'] > a[':wrong']
                            work.update(joint_wins=1, behind=int(worse), healthy=int(not worse))
            if ':admitted' in d:
                assert d[':channel'] == channel and record(d[':before']) == a
                z = record(d[':after'])
                admitted = set(d[':admitted'])
                active = set(d[':active'])
                # Retirement from one view can leave the operation
                # active in another. Rebuild both from their own deltas.
                prior = views.setdefault(channel, set())
                assert not admitted & prior and set(d[':retired']) <= prior
                prior.difference_update(d[':retired'])
                prior.update(admitted)
                assert active == set().union(*views.values())
                assert a[':skipped'] == z[':skipped'] == 0
                assert z[':right'] >= a[':right'] and z[':wrong'] <= a[':wrong']
                work.update(untested=len(proposed-tested), tempting=len(promising - admitted),
                            entire=int(z != a), added=len(admitted), removed=len(d[':retired']),
                            later_added=sum(birth[x] > 1 for x in admitted),
                            size=len(active), end_ok=z[':right'], end_err=z[':wrong'],
                            saved=a[':search']-z[':search'])
                assert work['checks'] == work['incumbent'] + work['new']
                assert work['new'] == sum(work[k] for k in ('positive','cost_only','conflict','hurt','flat','exact'))
                yield dict(run=run.name, start=start, end=step, hour=job['hour'], view=channel[1:],
                           **{k:work[k] for k in fields})
                work = None
    if work is not None:
        print(f"{run.name} unfinished campaign at {start} excluded", file=sys.stderr)


if __name__ == '__main__':
    p = ArgumentParser(description=__doc__)
    p.add_argument('runs',type=Path,nargs='+')
    p.add_argument('--info', default='score/h10/info')
    opt = p.parse_args()
    out = DictWriter(sys.stdout,fieldnames=['run','start','end','hour','view',*fields],
                     delimiter='\t', lineterminator='\n')
    out.writeheader()
    for path in opt.runs:
        out.writerows(decisions(path,path / opt.info))

