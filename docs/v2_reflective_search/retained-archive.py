"""Package or independently compare a within-task evidence experiment.
Wall measurements, CPU samples and allocator counters are machine dependent.
"""
import argparse
from pathlib import Path
import runpy
import tarfile

A = runpy.run_path(str(Path(__file__).with_name("retained-report.py")))


def stable(row):
    return {k:v for k,v in row.items() if k not in ("cpu-us","bytes")}


def compare(left,right):
    a,keys = A["collect"](left,2)
    b,also = A["collect"](right,2)
    assert keys==also and a.keys()==b.keys()
    for k,r in sorted(a.items()):
        s = b[k]
        assert stable(r)==stable(s), (k,[label for label in stable(r) if r[label]!=s[label]])
    print(len(a),"decisions agree except processor time and allocation counters")


def pack(src,archive):
    A["collect"](src,2)
    with tarfile.open(archive,"x:xz") as tar:
        for panel in A["panels"]:
            for j in range(2):
                f = src / f"{panel}-{j}.tsv"
                info = tarfile.TarInfo(f.name)
                info.size = f.stat().st_size
                with f.open("rb") as buf:
                    tar.addfile(info,buf)


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("src",type=Path)
    group = p.add_mutually_exclusive_group(required=True)
    group.add_argument("--pack",type=Path)
    group.add_argument("--compare",type=Path)
    arg = p.parse_args()
    if arg.pack:
        pack(arg.src,arg.pack)
    else:
        compare(arg.src,arg.compare)
