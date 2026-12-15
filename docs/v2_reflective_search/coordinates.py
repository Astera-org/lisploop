"""Compare coordinate-transfer.lisp output or matched runs of gates/arc1.py."""

import argparse
import csv
import json
from pathlib import Path


def read(path):
    if path.is_dir():
        with (path / "tasks.tsv").open() as f:
            for r in csv.DictReader(f, delimiter="\t"):
                r["route"] = r.get("coordinate", 0)
                r["cells"] = r["search"]
                yield r["file"], r
    else:
        with path.open() as f:
            fields = f.readline().split()
            for line in f:
                parts = line.strip().split(" ", len(fields) - 1)
                assert len(parts) == len(fields)
                yield (int(parts[0]), int(parts[1]), int(parts[2])), dict(zip(fields, parts))


def report(paths):
    cols = []
    labels = []
    reference = None
    for path in paths:
        data = list(read(path))
        col = dict(data)
        if not col or len(col) != len(data) or (cols and col.keys() != cols[0].keys()):
            raise ValueError(f"Different or duplicate tasks in {path}")
        if path.is_dir():
            spec = json.loads((path / "manifest.json").read_text())
            labels.append(spec.pop("arm"))
            if reference and spec != reference:
                raise ValueError("Different kernel, data or settings")
            reference = spec
        else:
            arm, = set(row["arm"] for _, row in data)
            labels.append(arm)
        cols.append(col)
    if len(labels) != len(set(labels)) or labels[0] != "cold":
        raise ValueError("Put the cold arm first and use distinct arms")
    a = cols[0]
    groups = [("all", list(a))]
    if all(isinstance(k, tuple) for k in a):
        assert len(a) == 228
        for i in range(1, 4):
            groups.append((f"rank{i}", [k for k in a if k[0] == i]))
        for i, s in enumerate(("unique", "repeated")):
            groups.append((s, [k for k in a if k[2] == i]))
    print("group arm n sound wrong ambiguous gains losses bettered_wrong new_wrong mutual cold_mutual arm_mutual "
          "search charged judge route complete cuts eliminated blocked rounds added oracle cpu")
    for name, ids in groups:
        def keys(col, labels):
            return {k for k in ids if col[k]["verdict"] in labels}

        def right(col):
            return keys(col, {"sound"})

        def wrong(col):
            return keys(col, {"wrong", "impostor"})

        base = right(a)
        for arm, col in zip(labels, cols):
            hits = right(col)
            mutual = base & hits
            cpu = sum(float(col[k]["cpu"].replace("d", "e")) for k in ids)
            print(name, arm, len(ids), len(hits), len(wrong(col)), len(keys(col, {"ambiguous", "ambiguous-fit", "underdetermined"})), len(hits - base), len(base - hits),
                  len(wrong(a) - wrong(col)), len(wrong(col) - wrong(a)), len(mutual),
                  *(sum(int(table[k]["cells"]) for k in mutual) for table in (a, col)),
                  *(sum(int(col[k].get(f, 0)) for k in ids) for f in
                    ["cells", "charged", "judge", "route", "complete", "cuts", "eliminated", "blocked", "rounds", "added", "oracle"]), round(cpu, 3))
    for name, col in zip(labels[1:-1], cols[1:-1]):
        for field in ("program", "verdict"):
            diff = [k for k in a if col[k][field] != cols[-1][k][field]]
            print(f"{name} vs {labels[-1]} {field} differences {len(diff)}")
    for k in a:
        if a[k]["verdict"] != cols[-1][k]["verdict"]:
            print(k, a[k]["verdict"], cols[-1][k]["verdict"], cols[-1][k]["winner"])


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("files", type=Path, nargs="+", help="cold, product, optional prefix, pullback files or ARC result folders")
    report(cli.parse_args().files)
