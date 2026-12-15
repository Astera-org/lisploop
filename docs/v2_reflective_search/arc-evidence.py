"""Cross-release ARC training comparisons. A model is never inferred from a score."""
import argparse
from collections import Counter
import csv
from hashlib import sha256
import json
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
OMIT = {'seconds', 'cpu', 'allocated'}


def load(path, version):
    spec = json.loads((path / 'manifest.json').read_text())
    totals = json.loads((path / 'summary.json').read_text())
    if version:
        manifest = HERE / 'versions' / version / 'SHA256SUMS'
        wanted = {p[3:]: h for h, p in (l.split() for l in manifest.read_text().splitlines())
                  if p.startswith('v2/') and (('/' not in p[3:] and p.endswith('.lisp')) or
                                               p[3:] in ('gates/common.lisp', 'gates/arc1.py', 'gates/arc1.lisp'))}
        assert wanted == spec['code'], (version, path)
    table = path / 'tasks.tsv'
    assert totals['sha256'] == sha256(table.read_bytes()).hexdigest()
    with table.open() as f:
        rows = list(csv.DictReader(f, delimiter='\t'))
    files = sorted(spec['source'], key=lambda f: sha256(f.encode()).digest())
    assert len(rows) == totals['n'] == len(files)
    assert Counter(r['verdict'] for r in rows) == totals['counts']
    assert Counter(r['winner'] for r in rows if r['verdict'] == 'sound') == totals['winners']
    for k in ('search', 'charged', 'judge'):
        assert sum(int(r[k]) for r in rows) == totals[k]
    for i, (r, name) in enumerate(zip(rows, files, strict=True)):
        assert i == int(r['index']) and r['file'] == name
        assert 0 <= int(r['coordinate']) <= int(r['search']) <= spec['budget']
        assert int(r['charged']) >= int(r['search']) and int(r['tests']) > 0
        if r['status'] == 'solved':
            assert r['program'] != 'nil' and 0 <= int(r['matches']) <= int(r['tests'])
            assert r['verdict'] == ('sound' if r['matches'] == r['tests'] else 'impostor')
        else:
            assert r['verdict'] not in ('sound', 'impostor')
    return spec, rows


def stable(rows):
    return [{k:v for k,v in r.items() if k not in OMIT} for r in rows]


def report(entries):
    out = csv.writer(sys.stdout, delimiter='\t', lineterminator='\n')
    out.writerow(('version arm split n right wrong ambiguous withheld_matches gained lost new_errors '
                  'fixed_errors other_terms common_ref common_arm search charged judge route cpu_ms').split())
    for i, (version, path) in enumerate(entries):
        spec, rows = load(path, version)
        if i == 0:
            reference, base = spec, rows
        assert all(spec[k] == reference[k] for k in ('source', 'split', 'budget'))
        def where(col, value):
            return {j for j, r in enumerate(col) if r['verdict'] == value}
        hits, errors = where(rows, 'sound'), where(rows, 'impostor')
        first, old = where(base, 'sound'), where(base, 'impostor')
        held = [r for r in rows if r['status'] == 'underdetermined']
        out.writerow([version, spec['arm'], spec['split'], len(rows), len(hits), len(errors), len(held),
                      sum(r['tests'] == r['matches'] for r in held), len(hits-first), len(first-hits),
                      len(errors-old), len(old-errors),
                      sum(a['program'] != b['program'] for a,b in zip(base,rows)),
                      *(sum(int(x[j]['search']) for j in first & hits) for x in (base, rows)),
                      *(sum(int(r[f]) for r in rows) for f in ('search','charged','judge','coordinate')),
                      round(1000*sum(float(r['cpu'].replace('d','e')) for r in rows))])


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('files', nargs='+', help='version=directory, reference first')
    p.add_argument('--equivalent', action='store_true', help='Require identical records barring timings and allocations')
    o = p.parse_args()
    items = [(name, Path(folder)) for name, folder in (s.split('=',1) for s in o.files)]
    if o.equivalent:
        records = [stable(load(path, v)[1]) for v, path in items]
        assert len(records) >= 2 and all(rows == records[0] for rows in records)
    report(items)

