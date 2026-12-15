"""Restore the indicated revisions and replay synthetic array experiments.

Use --match on the archive stem to replay one comparison. Pass a new
work directory or a shared collection of previously restored versions.
The metadata come from file names. No solver sees the name or a score.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
import lzma
from os import environ
from pathlib import Path
import re
from runpy import run_path
from subprocess import run

HERE = Path(__file__).resolve().parent
VER = run_path(str(HERE/'versions.py'))
RESULTS = HERE / 'results/value'


def experiment(stem):
    # Original pointwise studies, across widths, costs and oracle modes.
    m = re.fullmatch(r'(factor\d+)-value(-8)?(?:-(batch|counterexample|sequential|single))?-(.+)', stem)
    if m:
        version, big, mode, arm = m.groups()
        return version, 'value', [arm, '8000000' if big else '2000000', *([mode] if mode else [])]
    # Comparison of direct and pointwise schedules.
    m = re.fullmatch(r'pos1-(factor\d+)-(pullback|factor)-(blind|batch)', stem)
    if m:
        version, arm, mode = m.groups()
        return version, 'coordinate', [arm, *(['batch'] if mode == 'batch' else [])]
    m = re.fullmatch(r'(?:preserve|product|legal|plainreview|pricedreview)-(\w+)-(axis|val)-(blind|batch)', stem)
    if m:
        version, task, mode = m.groups()
        args = ['factor']
        if task == 'val':
            args.append('2000000')
        if mode == 'batch':
            args.append('batch')
        if version.startswith('rect'):
            args.append('--rectangles')
        return version, 'coordinate' if task == 'axis' else 'value', args


def rows(stream):
    fields = next(stream).split()
    return [{k: v for k,v in zip(fields, row.rstrip().split(' ', len(fields)-1), strict=True) if k != 'cpu'}
            for row in stream]


def replay(item):
    key, work, version, task, args = item
    dest = work / 'replayed' / key
    trace = RESULTS / (key + '.log.xz')
    env = environ.copy()
    if trace.exists():
        env['REVIEW_TRACE'] = '1'
    with dest.with_suffix('.txt').open('w') as out, dest.with_suffix('.log').open('w') as err:
        run(['sbcl','--dynamic-space-size','7000','--script', HERE / (task + '-transfer.lisp'), *args],
            check=True, env=env, cwd=work/version/'v2', stdout=out, stderr=err)
    if trace.exists():
        assert lzma.decompress(trace.read_bytes()) == dest.with_suffix('.log').read_bytes(), key
    with dest.with_suffix('.txt').open() as stream, lzma.open(RESULTS/(key+'.txt.xz'),'rt') as archive:
        before, after = rows(archive), rows(stream)
        # Three extra accounting columns were added after the first runs.
        assert len(after) == len(before) == (216 if task == 'value' else 228)
        for i,(a,b) in enumerate(zip(before,after,strict=True)):
            assert a.items() <= b.items() and b.keys()-a.keys() <= {'rounds','added','oracle'}, (key,i)
    print(f'{key} reproduced, {len(before)} problems', flush=True)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('work', type=Path)
    p.add_argument('--match', default='.')
    p.add_argument('--jobs', type=int, default=1)
    p.add_argument('--list', action='store_true')
    o = p.parse_args()
    work = o.work.resolve()
    jobs = []
    for file in sorted(RESULTS.glob('*.txt.xz')):
        key = file.name[:-7]
        parsed = experiment(key)
        if parsed and re.search(o.match, key):
            jobs.append((key,work,*parsed))
    if not jobs:
        p.error('No matching experiments')
    if o.list:
        for key, _, version, task, args in jobs:
            print(key, version, task+'-transfer.lisp', *args)
        return
    (work/'replayed').mkdir(parents=True, exist_ok=True)
    for version in sorted({r[2] for r in jobs}):
        source = HERE/'versions'/version
        if (work/version).exists():
            VER['validate'](work/version, source/'SHA256SUMS')
        else:
            VER['restore'](work/version, source)
    with ThreadPoolExecutor(max_workers=o.jobs) as runners:
        list(runners.map(replay, jobs))


if __name__ == '__main__':
    main()
