"""Check crossed families from value-transfer.lisp and compare to a fixed arm."""
from pathlib import Path
import argparse
import csv
import lzma
import sys


def read(path):
    src = path.open() if path.is_file() else lzma.open(str(path) + ".xz", "rt")
    rows = {}
    with src:
        header = next(src).split()
        for line in src:
            r = dict(zip(header, line.strip().split(" ", len(header)-1), strict=True))
            ix = tuple(r[f] for f in ("rank", "axis", "layout", "rule", "width"))
            assert ix not in rows and 0 <= int(r["axis"]) < int(r["rank"]) <= 3
            assert 0 <= int(r["route"]) <= int(r["search"]) <= int(r["charged"])
            assert r["verdict"] in ("sound", "wrong", "unsolved", "underdetermined", "refuted", "budget")
            if r["verdict"] in ("sound", "wrong"):
                assert r["program"] != "-"
            rows[ix] = r
    assert len(rows) == 216 and len(set(r["arm"] for r in rows.values())) == 1
    return rows


def compare(paths):
    data = [read(p) for p in paths]
    base = data[0]
    out = csv.writer(sys.stdout, delimiter="\t", lineterminator="\n")
    out.writerow(("file group n right wrong uncertain gains losses new_wrong fixed_wrong changed_terms "
                  "common_before common_now search charged judge route rounds added oracle cpu_ms").split())
    for path, treatment in zip(paths, data):
        assert treatment.keys() == base.keys()
        groups = {"all": list(base)}
        for k in base:
            rank, _, layout, rule, width = k
            for name in ("rank"+rank, layout, "width"+width, rule):
                groups.setdefault(name, []).append(k)
        for name, keys in groups.items():
            def where(rows, value):
                return {k for k in keys if rows[k]["verdict"] == value}
            s0, s = where(base, "sound"), where(treatment, "sound")
            w0, w = where(base, "wrong"), where(treatment, "wrong")
            out.writerow([path.stem, name, len(keys), len(s), len(w), len(where(treatment, "underdetermined")),
                          len(s-s0), len(s0-s), len(w-w0), len(w0-w),
                          sum(base[k]["program"] != treatment[k]["program"] for k in keys),
                          *(sum(int(x[k]["search"]) for k in s & s0) for x in (base, treatment)),
                          *(sum(int(treatment[k].get(f, int(f=="rounds"))) for k in keys)
                            for f in ("search","charged","judge","route","rounds","added","oracle")),
                          round(1000 * sum(float(treatment[k]["cpu"].replace("d","e")) for k in keys))])


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("files", type=Path, nargs="+", help="First sets the reference. Omit .xz.")
    compare(ap.parse_args().files)

