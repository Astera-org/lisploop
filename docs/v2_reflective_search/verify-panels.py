"""Compare all decision, accounting and nomination columns except elapsed time."""
import argparse
import csv
from pathlib import Path


def load(f):
    with f.open() as stream:
        return [{k:v for k,v in r.items() if k not in ("seconds","wall","cpu")}
                for r in csv.DictReader(stream, delimiter="\t")]


def compare(a,b):
    left_files = sorted(f.relative_to(a) for f in a.rglob("*.tsv"))
    assert left_files and left_files == sorted(f.relative_to(b) for f in b.rglob("*.tsv"))
    for path in left_files:
        first, second = load(a / path), load(b / path)
        assert len(first) and len(first)==len(second), path
        for i,(old,new) in enumerate(zip(first,second)):
            assert old == new, (path,i,[k for k in old if old[k]!=new.get(k)])
    print("Agreement on",len(left_files),"files")


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("reference",type=Path)
    p.add_argument("replica",type=Path)
    o = p.parse_args()
    compare(o.reference,o.replica)
