"""A deterministic open-agenda restart at normal prices, with all scoring paths."""
from argparse import ArgumentParser
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
from pathlib import Path
import runpy
import subprocess
import sys

R = runpy.run_path(str(Path(__file__).with_name('check_resume.py')))
OPTIONS = {
    'c': ['--admission', 'compositions'],
    'p': ['--admission', 'witness-first'],
    'q': ['--admission', 'witness-first', '--transport', '--confirm-model'],
}


def check(o):
    def run(cmd, dst):
        with (o.folder / (dst + '.txt')).open('x') as log:
            subprocess.run([sys.executable, '-I', *map(str, cmd)], cwd=o.tree / 'v2', check=True,
                           stdout=log, stderr=subprocess.STDOUT)

    def train(path, stop):
        opts = ['gates/x5.py', '--out', path, '--seed', '7711', '--packed', '--split', '--acquisition', 'roots',
                *OPTIONS[o.arm]]
        if stop:
            run([*opts, '--steps', 887], 'first')
            opts.append('--resume')
        run([*opts, '--steps', 1536], path.name)

    whole, part = (o.folder / k for k in ('whole', 'part'))
    with ThreadPoolExecutor(max_workers=2) as pool:
        workers = [pool.submit(train, p, p == part) for p in (whole, part)]
        for future in workers:
            future.result()
    print('Order 7711', o.arm)
    R['check'](whole, part)
    for item in ['manifest.json', 'events.sexp', 'state.sexp']:
        print(item, hashlib.sha256(b'\n'.join(R['canonicalized'](part / item))).hexdigest())
    run(['gates/x5-score.py', part, '--checkpoint', 'state', '--diagnostic', '--limit', 12,
         '--jobs', 3], 'score')
    folder = part / 'diagnostic/state'
    lib = runpy.run_path(str(o.tree / 'v2/gates/x5-summary.py'))
    spec, entries, arms, setup = lib['load_score'](folder)
    jobs = lib['table'](folder / 'info/jobs.tsv')
    assert spec['diagnostic'] and spec['ablations'] and spec['limit'] == 12
    assert len(jobs) == 1536 and int(jobs[-1]['epoch']) >= 2
    assert all(len(measured) == 12 for measured in arms.values())
    print('Jobs', len(jobs), 'epochs', jobs[-1]['epoch'], 'retained', jobs[-1]['solved'],
          'archive', len(entries), 'deployed', jobs[-1]['active'], 'controls including full', len(arms))
    assert sum(int(r['cells']) for r in jobs) == int(jobs[-1]['total'])
    assert sum(name.startswith('omit-') for name in arms) == int(jobs[-1]['active'])
    results = {}
    for name in sorted(arms):
        for task, row in sorted(arms[name].items()):
            stable = {k: v for k, v in row.items() if k not in ('cpu', 'seconds', 'allocated')}
            assert int(stable['search']) <= spec['budget']
            results[name, task] = stable
    raw = json.dumps(list(results.items()), sort_keys=True)
    print('Accounted cells', jobs[-1]['total'], 'diagnostic tasks', len(results),
          'digest', hashlib.sha256(raw.encode()).hexdigest())


if __name__ == '__main__':
    p = ArgumentParser(description=__doc__)
    p.add_argument('tree', type=Path)
    p.add_argument('folder', type=Path)
    p.add_argument('arm', choices=OPTIONS)
    opts = p.parse_args()
    opts.folder = opts.folder.resolve()
    opts.tree = opts.tree.resolve()
    opts.folder.mkdir(parents=True)
    check(opts)
