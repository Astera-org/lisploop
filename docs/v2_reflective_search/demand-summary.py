"""Check the refutation experiments and aggregate over paired questions."""
import argparse
from collections import Counter, defaultdict
from csv import DictReader, DictWriter
from pathlib import Path


def load(path):
    with path.open() as src:
        return list(DictReader(src, delimiter='\t'))


def save(path, rows):
    with path.open('w') as stream:
        writer = DictWriter(stream, fieldnames=list(rows[0]), delimiter='\t', lineterminator='\n')
        writer.writeheader()
        writer.writerows(rows)


def total(rows, key):
    return sum(int(row[key]) for row in rows)


def describe(label, name, pairs):
    reset, kept = zip(*pairs)
    def count(key, selected=kept):
        return sum(int(row[key]) == 32 for row in selected)

    return dict(group=label, subset=name, total=len(kept),
                explicit_ok=count("reference-score"), reset_ok=count("score", reset), kept_ok=count("score"),
                exact_all=sum(all(int(q[z]) == 32 for q in (x, y) for z in ("reference-score", "score")) for x, y in pairs),
                explicit=sum(int(t["reference-paid"]) for t in kept),
                reset=total(reset, "paid"), keep=total(kept, "paid"),
                cheaper=sum(int(t["paid"]) < int(t["reference-paid"]) for t in kept),
                saves=sum(int(x["paid"]) > int(y["paid"]) for x, y in pairs),
                equal=sum(int(x["paid"]) == int(y["paid"]) for x, y in pairs),
                explicit_trials=total(kept, "reference-trials"),
                reset_trials=total(reset, "trials"), kept_trials=total(kept, "trials"),
                reset_questions=total(reset, "new"), kept_questions=total(kept, "new"),
                conflicts=total(kept, "refutations"), reused=total(kept, "skips"),
                edges=total(kept, "edges"), calls=total(kept, "calls"),
                check=total(kept, "check"), verification=total(kept, "verify"))


def combine(folder, out):
    rows = load(folder/"exhaustive.tsv")
    assert len(rows) == 20 and len(set((t["context"], t["price"]) for t in rows)) == 20
    for r in rows:
        assert int(r["tasks"]) == int(r["outcomes"]) + int(r["misses"])
        assert int(r["comparisons"]) == int(r["tasks"]) * 2
    save(out/"reference.tsv", [{k:total(rows, k) for k in list(rows[0])[3:]}])
    groups = defaultdict(list)
    data = load(folder/"sample.tsv")
    assert len(data) % 2 == 0
    seen = Counter()
    for x,y in zip(data[::2], data[1::2]):
        assert all(x[k]==y[k] for k in x if k.startswith("reference") or k in ("truth", "context", "id", "minimum", "true-start"))
        assert (x["method"],y["method"]) == ("reset","keep")
        seen[y["context"]] += 1
        assert int(y["id"]) == seen[y["context"]] <=64
        for group in [("context",y["context"]),("size",y["minimum"]),("all","all")]:
            groups[group].append((x,y))
    assert len(seen)==10
    save(out/"paired.tsv", [describe(*key, pairs) for key,pairs in sorted(groups.items())])


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('folder', type=Path)
    p.add_argument('out',type=Path)
    args = p.parse_args()
    args.out.mkdir(parents=True,exist_ok=True)
    combine(args.folder, args.out)
