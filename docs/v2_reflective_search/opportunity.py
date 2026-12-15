"""Count subprograms in generating recipes. Never run in a search process.

Match a whole task expression below or at any node, allowing simultaneous
substitution of terms for its inputs. Repeated variables must match the
same tree. Each target counts once per potential supplier. This measures
syntactic opportunity, not identifiability from examples or semantic reuse.
"""
from argparse import ArgumentParser
from collections import defaultdict
from csv import DictReader, DictWriter
import json
from pathlib import Path
import runpy
import subprocess

HERE = Path(__file__).resolve().parent
GENERATE = runpy.run_path(str(HERE.parents[1] / 'v2/gates/make-x5-tasks.py'))
parse = GENERATE['parse_expression']


def nodes(tree):
    if not isinstance(tree, str):
        yield tree
        for x in tree[1:]:
            yield from nodes(x)


def match(p, t, env):
    if isinstance(p, str):
        return env.setdefault(p, t) == t
    return (isinstance(t, tuple) and p[0] == t[0] and len(p) == len(t)
            and all(match(a, b, env) for a, b in zip(p[1:], t[1:])))


def index(manifest):
    by_head = defaultdict(list)
    for name, info in manifest.items():
        if name.startswith('shift-'):
            continue
        expr = parse(info['expression'])
        for part in set(nodes(expr)):
            by_head[part[0]].append((name, part))

    result = {}
    for src, info in manifest.items():
        if not src.startswith('stream-'):
            continue
        expr = parse(info['expression'])
        all_hits, simple = set(), set()
        for name, part in by_head[expr[0]]:
            if name == src:
                continue
            env = {}
            if match(expr, part, env):
                all_hits.add(name)
                if all(isinstance(rhs, str) for rhs in env.values()):
                    simple.add(name)
        result[src] = all_hits, simple
    ops = {op: {k for k, _ in hits} for op, hits in by_head.items()}
    return result, ops


def rows(file):
    with file.open() as f:
        yield from DictReader(f, delimiter='\t')


def write_rows(path, data):
    with path.open('x') as f:
        dest = DictWriter(f, delimiter='\t', fieldnames=data[0], lineterminator='\n')
        dest.writeheader()
        dest.writerows(data)


def analyze(o):
    data = o.tree / 'v2/gates/results/tasks/x5'
    recipes = json.loads((data / 'index.json').read_text())
    opportunities, ops = index(recipes)
    groups = {k: {n for n in recipes if n.startswith(k + '-')} for k in ('stream', 'validation', 'transfer')}
    details, summaries, panel = [], [], {}
    for run in o.runs:
        seed = json.loads((run / 'manifest.json').read_text())['settings']['seed']
        if seed not in panel:
            n = len(groups['validation'])
            ids = subprocess.check_output(['sbcl', '--script', HERE / 'module-panel.lisp', str(seed), str(n)],
                                          cwd=o.tree / 'v2', text=True)
            panel[seed] = {f'validation-{int(k):05d}' for k in ids.split()}
            assert panel[seed] <= groups['validation'] and len(panel[seed]) == n // 3
        groups['panel'] = panel[seed]
        info = run / o.info
        first, found = {}, {}
        for j in rows(info / 'jobs.tsv'):
            if j['kind'] == 'solve':
                first.setdefault(j['id'], int(j['step']))
                if j['learned'] != 'nil':
                    found.setdefault(j['id'], (int(j['step']), int(j['hour'])))
        tasks = list(rows(info / 'recovery.tsv'))
        start = {r['task']: first.get(r['id'], float('inf')) for r in tasks}
        assert groups['stream'] <= set(start)
        hits = {}
        for r in tasks:
            name = r['task']
            if r['wide'] != 'checked' or r['held'] not in ('nil', 'checked'):
                continue
            born, hour = found[r['id']]
            cat = name not in opportunities
            h, simple = (ops.get(name, set()), set()) if cat else opportunities[name]
            future = {z for z in h & groups['stream'] if start[z] > born}
            row = dict(run=run.name, task=name, catalog=int(cat), hour=hour, step=born, entry=r['entry'],
                       depth=1 if cat else recipes[name]['depth'], active=int('1' in (r['general'], r['witness'])),
                       future=len(future), exposed=len({z for z in future if start[z] < float('inf')}))
            for col, universe in groups.items():
                row[col] = len(h & universe)
                row['simple_' + col] = len(simple & universe) if not cat else ''
            details.append(row)
            hits[name] = (h, simple, future)
        for label, selection in (
                ('catalog', lambda x: x['catalog']),
                ('stream', lambda x: not x['catalog']),
                ('early', lambda x: not x['catalog'] and x['hour'] == 1),
                ('later', lambda x: not x['catalog'] and x['hour'] > 1),
                ('active', lambda x: not x['catalog'] and x['active']),
                ('inactive', lambda x: not x['catalog'] and not x['active'])):
            subset = [r for r in details if r['run'] == run.name and selection(r)]
            row = dict(run=run.name, source=label, recovered=len(subset))
            for col in (*groups, 'future'):
                union = set().union(*(hits[x['task']][2 if col == 'future' else 0] for x in subset))
                row['any_' + col] = sum(x[col] > 0 for x in subset)
                row['twice_' + col] = sum(x[col] >= 2 for x in subset)
                row['incidence_' + col] = sum(x[col] for x in subset)
                row['covered_' + col] = len(union & groups.get(col, groups['stream']))
            row['both'] = sum(bool(x['panel']) and bool(x['transfer']) for x in subset)
            summaries.append(row)
    o.out.mkdir(parents=True, exist_ok=True)
    write_rows(o.out / 'opportunity.tsv', summaries)
    write_rows(o.out / 'patterns.tsv', details)


if __name__ == '__main__':
    v = ('u', 'xs')
    assert match(('f', 'xs', 'xs'), ('f', v, v), {})
    assert not match(('f', 'xs', 'xs'), ('f', v, 'xs'), {})
    assert match(('f', 'xs', 'ys'), ('f', v, 'xs'), {})
    p = ArgumentParser(description=__doc__)
    p.add_argument('tree', type=Path)
    p.add_argument('out', type=Path)
    p.add_argument('runs', nargs='+', type=Path)
    p.add_argument('--info', default='score/h10/info')
    analyze(p.parse_args())
