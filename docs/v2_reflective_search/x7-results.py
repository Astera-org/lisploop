"""Check and compare the X7 'keep' files by task, with optional placement controls.

Use the same full, pre-existing folds for every placement. The parser
reads only X7's flat numeric row header and delimited printed program.
"""

import argparse
import csv
from pathlib import Path
import re
from collections import defaultdict


def rows(paths, selected):
    data = {}
    for path in paths:
        text = ' '.join(path.read_text().lower().split())
        for line in text.split('(:idx ')[1:]:
            front, program = line.split(' :program ', 1)
            values = dict(re.findall(r':([a-z-]+) ([^ ]+)', ':idx ' + front))
            key = int(values['idx'])
            if key not in selected:
                continue
            assert key not in data
            assert values['verdict'] not in (':unverified', ':defect')
            rec = dict(idx=key, name=values['name'], family=values['family'],
                       verdict=values['verdict'].lstrip(':'), cells=int(values['cells']),
                       checked=int(values['checked-work']), reserve=int(values['fallback'] == 't'),
                       banks=int(values.get('wake-banks', 0)), winner=values.get('winner', '-'),
                       seconds=float(values['seconds']), program=program.split(' :params ', 1)[0])
            if "screen-cost" in values:
                rec.update(context=values["context"], screen=int(values["screen-cost"]))
                assert 0 <= rec["screen"] <= rec["cells"]
            assert 0 <= rec["cells"] <= rec["checked"]
            data[key] = rec
    if set(data) != selected:
        raise ValueError(f"Missing {len(selected - set(data))} results in {paths[0]}")
    return data


def write_table(path, table):
    with path.open("w", newline="") as out:
        w = csv.DictWriter(out, list(table[0]), delimiter='\t', lineterminator='\n')
        w.writeheader()
        w.writerows(table)


def report(folder, suite, extra, output):
    paths = defaultdict(list)
    idx = [int(key) for p in sorted(folder.glob(f"{suite}-f*-idxs.sexp"))
           for key in re.findall(r'\d+', p.read_text())]
    assert len(idx) == len(set(idx)) and idx
    keys = set(idx)
    for p in sorted(folder.glob(f"{suite}-*-f*.out.sexp")):
        paths[p.name[len(suite) + 1:].rsplit("-f", 1)[0]].append(p)
    if extra:
        for p in sorted(extra.glob(f"{suite}-*-*.sexp")):
            paths[p.name[len(suite) + 1:].rsplit("-", 1)[0]].append(p)
    cold = rows([folder / f"{suite}-main-p4.out.sexp"], keys)
    base = {i for i, r in cold.items() if r['verdict'] == 'sound'}
    totals, tasks = [], []
    for arm in ['cold-p4'] + sorted(paths):
        data = cold if arm == 'cold-p4' else rows(paths[arm], keys)
        assert all(r['name'] == cold[i]['name'] for i, r in data.items())
        sound = {i for i, r in data.items() if r['verdict'] == 'sound'}
        gain, loss = sound - base, base - sound
        mut = base & sound
        summary = dict(suite=suite, arm=arm, n=len(data), sound=len(sound),
                       wrong=sum(r['verdict'] == 'impostor' for r in data.values()),
                       gains=len(gain), losses=len(loss), reserve_losses=sum(data[i]['reserve'] for i in loss),
                       reserve_total=sum(r['reserve'] for r in data.values()),
                       banks=sum(r['banks'] for r in data.values()),
                       wake_tasks=sum(r['banks'] > 0 for r in data.values()),
                       cells=sum(r['cells'] for r in data.values()),
                       charged=sum(r['checked'] for r in data.values()),
                       mutual=len(mut), common_cold=sum(cold[i]['cells'] for i in mut),
                       common_arm=sum(data[i]['cells'] for i in mut),
                       direct=sum(bool(re.search(r'\((ref|hof)_', data[i]['program'])) for i in sound),
                       seconds=round(sum(r['seconds'] for r in data.values()), 4))
        if "screen" in next(iter(data.values())):
            summary.update(screen=sum(r["screen"] for r in data.values()),
                           trial=sum(r["context"] == ":trial" for r in data.values()),
                           defer=sum(r["context"] == ":defer" for r in data.values()))
        for i in sorted(keys):
            tasks.append(dict(suite=suite, arm=arm, cold=cold[i]['verdict'], **data[i]))
        totals.append(summary)
    if output:
        output.mkdir(exist_ok=True, parents=True)
        write_table(output / f"{suite}.tsv", totals)
        write_table(output / f"{suite}-tasks.tsv", tasks)
    return totals


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('work', type=Path)
    parser.add_argument('suites', nargs='*', default=['replay', 'lifted', 'eclist', 'lf250', '1darc-xfer'])
    parser.add_argument('--extra', type=Path)
    parser.add_argument('--out', type=Path)
    opt = parser.parse_args()
    for suite in opt.suites:
        totals = report(opt.work, suite, opt.extra, opt.out)
        print(*totals[0])
        for row in totals:
            print(*row.values())
