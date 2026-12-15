"""Validate blind review by exact trace, then measure finite-ledger refinement separately."""
from argparse import ArgumentParser
import csv
from hashlib import sha256
import lzma
from pathlib import Path
from runpy import run_path
import sys

read = run_path(str(Path(__file__).with_name('ordering.py')))['load']


def trace(txt):
    path = txt.with_suffix('.log')
    return path.read_bytes() if path.is_file() else lzma.open(str(path) + '.xz').read()


def stable(sample, variable_price=False):
    omit = {'cpu', 'charged'} if variable_price else {'cpu'}
    return {k: {a: b for a,b in v.items() if a not in omit} for k,v in sample.items()}


def summary(root):
    for tag, previous, variants in [('plainreview', 'preserve', ['factor13','review2']),
                                    ('pricedreview', 'product', ['rect1','rect3','rect4','rect5'])]:
        for kind in ['axis','val']:
            for mode in ['blind','batch']:
                for i, version in enumerate(variants):
                    file = root / f'{tag}-{version}-{kind}-{mode}.txt'
                    rows = read(file, 2000000)
                    if i == 0:
                        ref = rows
                        first = root / f'{previous}-{version}-{kind}-{mode}.txt'
                        assert stable(ref) == stable(read(first, 2000000)), first
                    assert rows.keys() == ref.keys()
                    digest = ''
                    if mode == 'blind':
                        log = trace(file)
                        assert log.count(b'\n') == len(rows)
                        if i == 0:
                            raw = log
                        assert log == raw and stable(rows, True) == stable(ref, True), file
                        digest = sha256(log).hexdigest()
                    def total(key):
                        return sum(int(row[key]) for row in rows.values())
                    def matching(d, which):
                        return {k for k, v in d.items() if v['verdict'] == which}
                    def difference(k):
                        return int(rows[k]['charged']) - int(ref[k]['charged'])
                    ok = matching(rows, 'sound')
                    before = matching(ref, 'sound')
                    yield dict(run=tag, tasks=kind, mode=mode, version=version, n=len(rows),
                               checked=len(ok), wrong=len(matching(rows, 'wrong')), gain=len(ok-before),
                               loss=len(before-ok), changed=sum(rows[k]['program'] != ref[k]['program'] for k in ref),
                               cheaper=sum(difference(k)<0 for k in ref), dearer=sum(difference(k)>0 for k in ref),
                               charged=total('charged'), search=total('search'), oracle=total('oracle'), judge=total('judge'),
                               rounds=total('rounds'), examples=total('added'), trace=digest)


if __name__ == '__main__':
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('root', type=Path)
    output = list(summary(parser.parse_args().root))
    w = csv.DictWriter(sys.stdout, fieldnames=output[0].keys(), delimiter='\t', lineterminator='\n')
    w.writeheader()
    w.writerows(output)
