"""Contrast all four combinations of direct and contextual new definitions."""
import csv
import json
from pathlib import Path
from runpy import run_path
import argparse
import sys

support = run_path(str(Path(__file__).with_name('restrict.py')))
load = support['table']
names = support['symbols']


def matrix(root,folder):
    here = root/'gates/results/cycle4567/score/state'
    index = json.loads((root/'gates/results/tasks/x5/index.json').read_text())
    def spec(which):
        return json.loads((folder/('directA-'+which)/'settings.json').read_text())
    bare = set(spec('bare')['names'])
    other, = set(spec('new')['names'])-bare
    assert len(bare)==4
    both = names(load(here/'full/setup.tsv')[0]['names'])
    rows = {}
    for k,source,drop in [('both',here/'full',set()),('pair',here/('omit-'+other),{other}),
                          ('context',folder/'directA-bare/full',bare),
                          ('neither',folder/'directA-new/full',bare|{other})]:
        rows[k] = support['data'](source,both-drop)
    ids = sorted(rows['both'])
    assert len(ids)==480 and all(sorted(r)==ids for r in rows.values())
    for k0,k1 in [('neither','context'),('neither','pair'),('neither','both'),
                  ('context','both'),('pair','both')]:
        for group in ('all','A','B','transfer','shift'):
            tasks = [i for i in ids if group in ('all',index[i]['family'],i.split('-')[0])]
            a,b = rows[k0],rows[k1]
            def checked(x):
                return {i for i in tasks if x[i]['verdict']=='checked'}
            def wrong(x):
                return {i for i in tasks if x[i]['verdict']=='wrong'}
            def cost(x):
                return sum(int(x[i]['search'])+int(x[i]['verification']) for i in tasks)
            def using(x):
                return {i for i in checked(x) if bare.intersection(names(x[i]['used']))}
            add = checked(b)-checked(a)
            yield dict(before=k0,after=k1,sample=group,tests=len(tasks),
                       initial=len(checked(a)),checked=len(checked(b)),wrong=len(wrong(b)),
                       gained=len(add),lost=len(checked(a)-checked(b)),
                       new_wrong=len(wrong(b)-wrong(a)),fixed=len(wrong(a)-wrong(b)),
                       paid_before=cost(a),paid_after=cost(b),saved=cost(a)-cost(b),
                       pairs=len(using(b)),via_pair=len(add&using(b)),
                       via_context=sum(other in names(b[i]['used']) for i in add),
                       identical=sum(a[i]['program']==b[i]['program'] for i in tasks))


if __name__=='__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('tree',type=Path)
    p.add_argument('folder',type=Path,default=support['SUMMARY'].parent/'restrict',nargs='?')
    o = p.parse_args()
    rows = list(matrix(o.tree,o.folder))
    w = csv.DictWriter(sys.stdout,fieldnames=rows[0],delimiter='\t',lineterminator='\n')
    w.writeheader()
    w.writerows(rows)
