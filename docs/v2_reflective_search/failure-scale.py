"""Aggregate decisions and requirement checks with the original bills intact."""
import argparse
import csv
from pathlib import Path
import sys

def load(where):
    for file in sorted(where.glob('*.tsv')):
        with file.open() as src:
            table = list(csv.DictReader(src,delimiter='\t'))
        if not table or len(table)!=40:
            raise ValueError(file)
        def total(key): return sum(int(row[key]) for row in table)
        methods = ['plain', 'block', 'step']
        if any(int(r['checks']) != sum(int(r[k+'-work']) for k in methods) for r in table):
            raise ValueError(f'Missing costs at {file}')
        fields = ('work','paid','checks',*(name+tail for name in methods for tail in ('','-attempts','-work')))
        yield dict(file=file.stem,checked=sum(t['verdict']=='sound' for t in table),wrong=sum(t['verdict']=='impostor' for t in table),
                   subjects=sum(int(t['checks']) > 0 for t in table), **{k:total(k) for k in fields})

if __name__=='__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('receipts',type=Path)
    out=list(load(p.parse_args().receipts))
    if len(out)!=8:raise ValueError('Need all eight comparisons')
    writer=csv.DictWriter(sys.stdout,fieldnames=out[0].keys(),delimiter='\t',lineterminator='\n')
    writer.writeheader()
    writer.writerows(out)
