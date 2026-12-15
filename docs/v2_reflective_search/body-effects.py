"""Independently compare the integrated solver and account for each added fold."""
import argparse
from collections import Counter, defaultdict
import csv
import json
import lzma
from pathlib import Path
import runpy

ops = runpy.run_path(str(Path(__file__).with_name("responses.py")))


def read(root, name):
    rows = defaultdict(dict)
    with lzma.open(root / name / "probes.tsv.xz", "rt") as f:
        for r in csv.DictReader(f, delimiter="\t"):
            k = r["state"], int(r["id"].split("-")[1])
            group = rows[r["mode"]]
            assert k not in group
            group[k] = r
    return rows


def check(before, after, label):
    assert before.keys() == after.keys()
    # The integrated version keeps basic instrumentation only.
    fields = set(next(iter(after.values()))) - {"us", "mode"}
    diffs = Counter()
    changed = []
    for k, a in before.items():
        b = after[k]
        delta = sorted(f for f in fields if a[f] != b[f])
        if delta:
            diffs.update(delta)
            changed.append(dict(panel=label, state=k[0], id=k[1], fields=",".join(delta),
                                earlier=a["truth"], now=b["truth"], work=int(b["cells"])-int(a["cells"])))
    print(label, len(before), len(changed), "different", dict(diffs))
    return changed


def effects(rows, meta):
    groups = defaultdict(list)
    for state, i in sorted(rows["direct"]):
        r = meta[i]
        assert r["id"] == i
        consumer = r["kind"] if r["group"] != "shuffled" else "shuffled-" + r["kind"]
        for label in ("all", state, r["group"], consumer, r["group"] + "/" + r["recipe"].split("-", 1)[1]):
            groups[label].append((state, i))
    for ref in ("direct", "both"):
        for method, answers in rows.items():
            assert answers.keys() == rows[ref].keys()
            for group, keys in groups.items():
                trials = [answers[k] for k in keys]
                prior = [rows[ref][k] for k in keys]
                wins = Counter(i for (s, i), r in zip(keys, trials, strict=True) if ops["right"](r))
                row = dict(ref=ref, mode=method, group=group, n=len(keys), distinct=len(wins),
                           every=sum(n == len(ops["KEYS"]) for n in wins.values()))
                yield ops["compare"](trials, prior, row)


def main(a):
    tasks = json.loads(a.panel.with_suffix(".json").read_text())
    first = read(a.source, "nested")
    assert len(tasks) == 300 and len(first["direct"]) == 1200
    rows = list(effects(first, tasks))
    changes = []
    for source, ref, dest in [(first, "nested", "integratedNested"),
                              (read(a.source, "pool1"), "pool1", "integratedFresh")]:
        changes.extend(check(source["augment"], read(a.source, dest)["site"], ref))
    a.out.mkdir(exist_ok=True, parents=True)
    ops["table"](a.out / "effects.tsv", rows)
    if changes:
        ops["table"](a.out / "differences.tsv", changes)
        raise ValueError("The integrated solver diverged. Inspect the rows above.")
    if a.compare:
        assert (a.out / "effects.tsv").read_bytes() == (a.compare / "effects.tsv").read_bytes()


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("source", type=Path)
    p.add_argument("panel", type=Path)
    p.add_argument("out", type=Path)
    p.add_argument("--compare", type=Path)
    main(p.parse_args())
