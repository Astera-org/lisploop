"""Check service receipts and match public tasks under new search options."""
import argparse
from collections import defaultdict
from csv import DictReader, DictWriter
from pathlib import Path


def inspect(path):
    with path.open() as src:
        table = DictReader(src, delimiter="\t")
        if len(set(table.fieldnames)) != len(table.fieldnames):
            raise ValueError(f"Repeated header at {path}")
        rows = list(table)
    if not rows or any(None in r or None in r.values() for r in rows):
        raise ValueError(f"Bad receipt at {path}")
    return rows


def write(file, rows):
    with file.open('w') as out:
        if rows:
            writer = DictWriter(out, fieldnames=list(rows[0]), delimiter='\t', lineterminator='\n')
            writer.writeheader()
            writer.writerows(rows)


def ok(r):
    return r['verdict']=='sound'


def wrong(r):
    return r['verdict']=='impostor'


def installed(r):
    return int(r['d-hit'])>0


def total(rows, k):
    return sum(int(r[k]) for r in rows)


def stats(name, method, pairs):
    before, after = zip(*pairs)
    both = [(a,b) for a,b in pairs if ok(a) and ok(b)]
    changed = [(a,b) for a,b in pairs if a['verdict']!=b['verdict'] or a['program']!=b['program']]
    return dict(panel=name, method=method, n=len(pairs),
                checked=sum(map(ok,after)), wrong=sum(map(wrong,after)),
                gains=sum(not ok(a) and ok(b) for a,b in pairs),
                losses=sum(ok(a) and not ok(b) for a,b in pairs),
                added_wrong=sum(not wrong(a) and wrong(b) for a,b in pairs),
                fixed=sum(wrong(a) and not wrong(b) for a,b in pairs),
                changed=len(changed), changed_with_return=sum(installed(b) for a,b in changed),
                gains_with_return=sum(not ok(a) and ok(b) and installed(b) for a,b in pairs),
                losses_with_return=sum(ok(a) and not ok(b) and installed(b) for a,b in pairs),
                paid=total(after,"paid"), work=total(after,"work"), checks=total(after,"checks"),
                common=len(both), prior_common=sum(int(a['work']) for a,b in both),
                common_work=sum(int(b['work']) for a,b in both),
                eligible=sum(int(r["d-opened"])>0 for r in after),
                returned=sum(map(installed,after)), enumeration=total(after,"enumeration"),
                accounting=total(after,'counting'), **{k:total(after,k) for k in after[0] if k.startswith("d-")})


def match(o):
    o.out.mkdir(parents=True, exist_ok=True)
    lines=defaultdict(list)
    changes=[]
    for file in sorted(o.sources.glob("*.tsv")):
        data=inspect(file)
        cases=defaultdict(dict)
        for r in data:
            i=int(r['i'])
            assert r['method'] not in cases[i]
            assert r['d-unverified']=='0' and r['verdict']!='defect'
            assert int(r['d-paid'])<=int(r['work'])<=int(r['paid'])
            if o.budget:
                assert int(r["work"])<=o.budget, r
            cases[i][r['method']]=r
        if o.control:
            firsts=inspect(o.control/file.name)
            assert len(cases)==len(firsts)
            for row in firsts:
                initial=cases[int(row['i'])]['off']
                if any(row[k]!=initial[k] for k in row):
                    raise ValueError(f"Control differs at {file} {row} vs {initial}")
        for i, methods in cases.items():
            if set(methods)!=set(o.methods):
                raise ValueError(f"Incomplete {file} row {i}")
            a=methods['off']
            for method,r in methods.items():
                for k in ('name','i','suite','dictionary'):
                    assert a[k]==r[k]
                for key in ('all',file.stem):
                    lines[key,method].append((a,r))
                if r['verdict']!=a['verdict'] or r['program']!=a['program']:
                    changes.append({**r, **{'prior-'+k:a[k] for k in ('verdict','work','winner','program')}})
    write(o.out/'service.tsv', [stats(k, arm, pairs) for (k,arm),pairs in lines.items()])
    write(o.out/'changes.tsv', changes)


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('sources', type=Path)
    p.add_argument('out',type=Path)
    p.add_argument('--control', type=Path)
    p.add_argument('--budget', type=int)
    p.add_argument('--methods', nargs='+', default=('off','feedback','t'))
    match(p.parse_args())
