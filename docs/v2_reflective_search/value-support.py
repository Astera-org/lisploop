"""Study address quotients using only the given rows on the development split."""
import argparse
import csv
from pathlib import Path
import runpy
import subprocess
import sys

HERE = Path(__file__).resolve().parent
P = runpy.run_path(str(HERE / 'partition.py'))


def run(o):
    root = o.tree.resolve() / 'v2'
    tools = runpy.run_path(str(root / 'gates/arc1.py'))
    files = sorted(o.source.glob('*.json'), key=lambda p: tools['hashlib'].sha256(p.name.encode()).digest())
    assert len(files) == 400
    subset = files[:200]
    folder = o.folder.resolve()
    folder.mkdir(parents=True)
    samples = folder / 'development.sexp'
    digest = {p.name: tools['sha'](p) for p in subset}
    import json
    old = HERE / 'results/axes/develop-pullback/manifest.json'
    assert digest == json.loads(old.read_text())['source']
    tools['encode'](subset, range(200), 'train', samples, digest)
    for mode in ['cuts', 'direct']:
        with (folder / (mode+'.sexp')).open('x') as f, (folder / (mode+'.log')).open('x') as err:
            subprocess.run(['sbcl', '--dynamic-space-size', '6000', '--script', HERE / 'value-support.lisp',
                            samples, mode], check=True, cwd=root, stdout=f, stderr=err)


def aggregate(folder):
    with (HERE / 'results/axes/develop-pullback/tasks.tsv').open() as fp:
        prior = list(csv.DictReader(fp, delimiter='\t'))
    arms = [P['load'](str(folder / arm)) for arm in ('cuts', 'direct')]
    out = csv.writer(sys.stdout, delimiter='\t', lineterminator='\n')
    out.writerow(('i file prior method status material positions addresses distinct direct attempts skipped '
                  'conflicts arity classes shared supported cost').split())
    for j, (base, cuts, direct) in enumerate(zip(prior, *arms, strict=True)):
        assert int(base['index']) == j == cuts[':id'] == direct[':id']
        if ':limit' not in (cuts[':status'], direct[':status']):
            for k in (':status', ':material', ':columns', ':first', ':supported', ':eligible', ':tried', ':direct'):
                assert cuts[k] == direct[k]
        for name, r in [('cuts', cuts), ('direct', direct)]:
            assert 0 <= r[':cost'] == sum(t[2] for t in r[':charges']) <= 20_000_000
            assert r[':tried'] >= r[':avoided']
            if r[':supported']:
                assert r[':supported'][1] == r[':supported'][2]
            first = r[':first'][:3] if r[':first'] else (0, 0, 0)
            out.writerow([j, base['file'], base['verdict'], name, r[':status'][1:], int(bool(r[':material'])),
                          r[':pixels'], r[':pairs'], r[':columns'], int(bool(r[':direct'])),
                          r[':tried'], r[':avoided'], r[':conflicts'], *first,
                          r[':supported'][0] if r[':supported'] else 0, r[':cost']])


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('folder', type=Path)
    parser.add_argument('--tree', type=Path)
    parser.add_argument('--source', type=Path)
    options = parser.parse_args()
    if options.tree:
        run(options)
    aggregate(options.folder)
