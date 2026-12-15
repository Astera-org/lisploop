"""Compare blind ambiguity decisions with separately archived judgments."""

import argparse
from collections import defaultdict
import csv
import io
import lzma
from pathlib import Path
import tarfile

CASES = [("functional", "basisshort"), ("triple", "basisshort"), ("triple", "vetted"),
         ("1877", "off"), ("1877", "both"), ("4195", "off"), ("4195", "both")]


def compressed(path):
    with lzma.open(path, "rt") as f:
        return list(csv.DictReader(f, delimiter="\t"))


def report(results, group, arm):
    name = f"{group}-{arm}"
    path = results / "ambiguity"
    data = compressed(path / f"{name}.tsv.xz")
    check = (path / f"{name}.check").read_text()
    assert check.startswith(f'{len(data)} decisions, {sum(r["decision"] == "rival" for r in data)} separating')
    if group.isnumeric():
        scored = compressed(results / "x5" / f"rivals-{name}.tsv.xz")
        lookup = {(r["sample"], r["id"]): r for r in scored}
        field = "program"
        cap = 5_000_000
        modes = 1
    else:
        with tarfile.open(results / group / "decisions.tar.xz") as f:
            scored = list(csv.DictReader(io.TextIOWrapper(f.extractfile(arm + "/table.tsv")), delimiter="\t"))
        lookup = {("functions", r["id"]): r for r in scored}
        field = "code"
        cap = 1_000_000
        modes = 2
    assert len(data) == modes * len(lookup)
    assert len({(r["sample"], r["id"], r["mode"]) for r in data}) == len(data)
    stats = defaultdict(list)
    for r in data:
        prev = lookup[r["sample"], r["id"]]
        assert r["search"] == prev["search"], (name, r, prev)
        assert (r["status"] == "solved") == (prev["status"] == "solved")
        if r["status"] == "solved":
            assert r["answer"] == prev[field]
        assert 0 <= int(r["extra"]) <= min(cap // 4, cap - int(r["search"]))
        assert (r["decision"] == "skip") == (r["status"] != "solved")
        r["correct"] = prev["verdict"] in ("sound", "checked")
        r["wrong"] = prev["verdict"] == "wrong"
        assert r["correct"] + r["wrong"] == (r["status"] == "solved")
        stats[r["sample"], r["mode"]].append(r)
    for (sample, mode), rows in stats.items():
        answers = [r for r in rows if r["decision"] != "skip"]
        changes = [r for r in rows if r["decision"] == "rival"]
        yield [group, arm, sample, mode, len(rows), *(sum(r[k] for r in records)
               for records in (answers, changes) for k in ("correct", "wrong")),
               *(sum(r["decision"] == code for r in rows) for code in ("none", "absent", "cutoff", "fuel")),
               sum(r["decision"] not in ("none", "absent", "cutoff", "fuel", "rival") for r in answers),
               sum(int(r["extra"]) for r in rows), ",".join(r["id"] for r in changes)]


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("results", type=Path)
    opts = cli.parse_args()
    print("set dictionary group probes tasks sound wrong lost prevented none absent cutoff fuel other "
          "extra ids".replace(" ", "\t"))
    for pair in CASES:
        for values in report(opts.results, *pair):
            print(*values, sep="\t")
