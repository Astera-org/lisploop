"""Check identical controls and compare decisions by the outer operation of the teacher."""
import argparse
import csv
import itertools
import json
from collections import defaultdict
from pathlib import Path
import runpy

R = runpy.run_path(str(Path(__file__).with_name("step-report.py")))
EARLY = ("ordinary", "prefix", "slice")
FINAL = ("ordinary", "prefix", "predicate")


def paired(answers):
    pairs = list(answers)
    old, new = zip(*pairs)
    result = R["compare"](pairs)
    correct = [(a,b) for a,b in pairs if a["verdict"] == b["verdict"] == "checked"]
    wrong = [(a,b) for a,b in pairs if b["verdict"] == "wrong"]
    def col(data, name):
        return sum(row[name] for row in data)
    def count(data, name):
        return sum(row["verdict"] == name for row in data)
    result.update(batches=len(pairs), teachers=len({r["id"] for r in old}),
                  before=count(old,"checked"), after=count(new,"checked"),
                  old_errors=count(old,"wrong"), errors=count(new,"wrong"),
                  work=col(new,"paid"), previous=col(old,"paid"),
                  common_before=sum(a["paid"] for a,b in correct),
                  common_after=sum(b["paid"] for a,b in correct),
                  error_saved=sum(a["paid"]-b["paid"] for a,b in wrong),
                  tests_before=col(old,"tested"), tests=col(new,"tested"),
                  fewer=sum(a["paid"]>b["paid"] for a,b in pairs),
                  more=sum(a["paid"]<b["paid"] for a,b in pairs))
    return result


def compare(o):
    dev = R["load"](o.read/"length/dev", EARLY)
    test = R["load"](o.read/"filter/dev", FINAL[1:])
    for key, data in dev.items():
        old = data["prefix"]
        control = test[key]["prefix"].copy()
        assert control.pop("replay") == control.pop("excluded") == 0
        assert old == control
        data["predicate"] = test[key]["predicate"]
    rows = []
    for draw, population, data in (
            ("20270301", o.dev, dev),
            ("20270513", o.fresh, R["load"](o.read/"length/fresh", EARLY)),
            ("20270526", o.last, R["load"](o.read/"integrated/fresh", FINAL))):
        info = json.loads((population/"index.json").read_text())
        group = defaultdict(list)
        for (name,key,cap,i), answers in sorted(data.items()):
            root = info[f"validation-{i:05d}"]["root"]
            for a,b in itertools.combinations(answers,2):
                for kind in (root,"all"):
                    group[cap,a,b,kind].append((answers[a],answers[b]))
        for (cap,a,b,kind), pairs in sorted(group.items()):
            assert len(pairs) == (1536 if kind == "all" else 384)
            rows.append(dict(draw=draw, cap=cap, start=a, end=b, teacher=kind, **paired(pairs)))
    with o.out.open("w", newline="") as file:
        w = csv.DictWriter(file, list(rows[0]), delimiter="\t", lineterminator="\n")
        w.writeheader()
        w.writerows(rows)


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    for key in ("read", "dev", "fresh", "last", "out"):
        p.add_argument(key,type=Path)
    compare(p.parse_args())
