"""Aggregate the pre-specified schedule comparisons on the same tasks."""
import csv
import sys
from pathlib import Path
from collections import defaultdict

table=defaultdict(list)
with open(Path(sys.argv[1])/'paired.tsv') as src:
    for row in csv.DictReader(src,delimiter='\t'):
        if row['section']=='all':
            for key in ('all',row['checkpoint']):
                table[key,row['view']].append(row)

out=csv.writer(sys.stdout,delimiter='\t',lineterminator='\n')
fields='n before prior_wrong checked wrong gains losses new_wrong mutual common_base common_arm prior_paid paid net_saved witness_delta'.split()
out.writerow(['stage','contrast',*fields])
for (stage,name),rows in table.items():
    assert len(rows)=={'all':10,'pass1':2,'state':8}[stage]
    out.writerow([stage,name,*(sum(int(row[k]) for row in rows) for k in fields)])
