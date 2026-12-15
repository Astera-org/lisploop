"""Compare a list of task-matched value or address experiments to the first."""
from argparse import ArgumentParser
from csv import DictWriter
import lzma
from pathlib import Path
import sys


def load(p, cap):
    get = p.open() if p.exists() else lzma.open(str(p) + '.xz', 'rt')
    data = {}
    with get as f:
        header = next(f).split()
        position = 'id' in header
        fields = ('rank', 'id', 'repeats') if position else ('rank', 'axis', 'layout', 'rule', 'width')
        for line in f:
            row = dict(zip(header, line.rstrip().split(' ', len(header)-1), strict=True))
            key = tuple(row[k] for k in fields)
            if position:
                row['search'] = row.pop('cells')
            assert key not in data and int(row['rank']) in (1,2,3)
            assert 0 <= int(row['route']) <= int(row['search']) <= cap
            assert int(row['charged']) >= int(row['search'])
            assert 1 <= int(row['rounds']) <= int(row['added']) + 1 <= 8
            assert row['verdict'] in ('sound','wrong','unsolved','budget','partial','underdetermined','refuted')
            if row['verdict'] in ('sound', 'wrong'):
                assert row['program'] != '-'
            data[key] = row
    assert len(data) == (228 if position else 216)
    assert len(set(r['arm'] for r in data.values())) == 1
    return data


def compare(files, cap):
    base = load(files[0], cap)
    for path in files:
        current = load(path, cap)
        assert current.keys() == base.keys()
        for group in ('all','1','2','3'):
            keys = {k for k in base if group == 'all' or k[0] == group}

            def which(table, status):
                return {k for k in keys if table[k]['verdict'] == status}

            def cost(table, by, chosen=keys):
                return sum(int(table[k][by]) for k in chosen)

            checked, other = which(current, 'sound'), which(base, 'sound')
            wrong, oldwrong = which(current, 'wrong'), which(base, 'wrong')
            shared = checked & other
            yield dict(run=path.stem, rank=group, n=len(keys), checked=len(checked), wrong=len(wrong),
                       uncertain=len(which(current,'underdetermined')), partial=len(which(current,'partial')),
                       gain=len(checked-other), loss=len(other-checked), new_wrong=len(wrong-oldwrong),
                       fixed_wrong=len(oldwrong-wrong),
                       changed=sum(base[k]['program'] != current[k]['program'] for k in keys),
                       common_before=cost(base, 'search', shared), common_now=cost(current, 'search', shared),
                       **{k: cost(current,k) for k in 'search charged judge route rounds added oracle'.split()},
                       lost=','.join(sorted('/'.join(k) for k in other-checked)),
                       gained=','.join(sorted('/'.join(k) for k in checked-other)))


if __name__ == '__main__':
    cli = ArgumentParser(description=__doc__)
    cli.add_argument('files', nargs='+', type=Path)
    cli.add_argument('--cap', type=int, default=2_000_000)
    o = cli.parse_args()
    results = list(compare(o.files, o.cap))
    w = DictWriter(sys.stdout, fieldnames=results[0], delimiter='\t', lineterminator='\n')
    w.writeheader()
    w.writerows(results)
