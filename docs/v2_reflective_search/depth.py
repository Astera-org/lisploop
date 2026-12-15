"""Pair archived X6 decisions. No solver or training material required."""

import argparse
import csv
import io
import json
from pathlib import Path
import re
from statistics import mean
import tarfile


class Results:
    def __init__(self, path):
        with tarfile.open(path / "decisions.tar.xz") as tar:
            self.files = {m.name: tar.extractfile(m).read().decode() for m in tar if m.isfile()}
        assert self.files["summary.tsv"] == (path / "summary.tsv").read_text()
        self.recipes = json.loads(self.files["inputs/recipes.json"])
        self.arms = {k.split("/")[0]: list(csv.DictReader(io.StringIO(v), delimiter="\t"))
                     for k, v in self.files.items() if k.endswith("/table.tsv")}
        self.all = set(range(len(self.recipes)))
        self.other = {k for k in self.all if self.arms["equations"][k]["whole"] == "0"}
        for rows in self.arms.values():
            assert len(rows) == len(self.all)
            for i, row in enumerate(rows):
                assert int(row["id"]) == self.recipes[i]["id"] == i
                assert int(row["verify"]) + int(row["search"]) == int(row["total"])

    def check(self, original):
        assert self.recipes == original.recipes
        for arm in original.arms:
            for a, b in zip(self.arms[arm], original.arms[arm], strict=True):
                assert a.keys() == b.keys() and all(a[k] == b[k] for k in a if k != "cpu")

    def score(self, arm, ids):
        t = self.arms[arm]
        return {i for i in ids if t[i]["verdict"] == "sound"}

    def cost(self, arm, ids, metric="total"):
        return sum(int(self.arms[arm][i][metric]) for i in ids)

    def pair(self, a, b, ids):
        before, after = self.score(a, ids), self.score(b, ids)
        both, gain, loss = before & after, after - before, before - after
        return [len(ids), len(before), len(after),
                *(sum(self.arms[arm][i]["verdict"] == "wrong" for i in ids) for arm in (a, b)),
                len(gain), len(loss), len(both),
                *(self.cost(arm, g) for g in (ids, both) for arm in (a, b)),
                sum(bool(self.arms[b][i]["uses"]) for i in gain),
                sum(int(self.arms[b][i]["nested"]) for i in gain),
                *(join(g) for g in (gain, loss))]

    def draws(self, arm, ids):
        t = self.arms[arm]
        log = self.files[arm + "/solve.log"]
        law = re.findall(r"Draw choices (\d+) pool (\d+) target (\d+) size (\d+) law (\d+)", log)
        assert len(law) == 11
        bits = int(re.search(r"Experimental definitions 11 bits (\d+)", log)[1])
        select = int(re.search(r"Selection (\d+) diagnostics", log)[1])
        return [len(self.score(arm, ids)), sum(t[i]["verdict"] == "wrong" for i in ids), self.cost(arm, ids),
                bits, select, sum(int(x[-1]) for x in law), sum(abs(int(x[2]) - int(x[3])) for x in law)]


def join(ids):
    return ",".join(str(k) for k in sorted(ids))


def table(dest, header, rows):
    with dest.open("w") as out:
        dst = csv.writer(out, delimiter="\t", lineterminator="\n")
        dst.writerow(header.split())
        dst.writerows(rows)


def contrast(data, tag, pairs):
    for key, ids in [("all", data.all), ("other", data.other)]:
        for a, b in pairs:
            yield [tag, key, a, b, *data.pair(a, b, ids)]


def controls(data, tag, prefix, baseline):
    for group, ids in [("all", data.all), ("other", data.other)]:
        for policy in ("uniform", "nearest"):
            arms = [f"{prefix}{policy}-{i}" for i in range(3001, 3033)]
            values = [data.draws(a, ids) for a in arms]
            solves, errors, costs, bits, work, matching, difference = zip(*values, strict=True)
            target = prefix + "short"
            level = len(data.score(target, ids))
            yield [tag, group, policy, len(arms), len(data.score(baseline, ids)), level,
                   min(solves), mean(solves), max(solves), sum(n >= level for n in solves),
                   sum(errors), data.cost(target, ids), min(costs), mean(costs), max(costs),
                   mean(bits), mean(work), mean(matching), mean(difference)]


def analyze(root, out):
    out.mkdir(parents=True, exist_ok=True)
    old = Results(root / "depth")
    first = Results(root / "functional")
    draws = Results(root / "choice")
    first.check(old)
    draws.check(old)
    new = Results(root / "triple")
    assert "admission/chosen.sexp" in new.files
    vet = new.files["admission/chosen.sexp"].splitlines()[1:]
    assert new.files["vetted/entries.sexp"].splitlines() == new.files["basis/entries.sexp"].splitlines() + vet
    assert all(e in first.files["basisshort/entries.sexp"].splitlines() for e in vet)
    pairs = [("primitives", "library"), ("library", "equations"), ("library", "short"),
             ("library", "long"), ("short", "basisshort"), ("library", "basis"),
             ("library", "basisshort"), ("basis", "basisshort")]
    comparisons = [*contrast(first, "two", pairs + [("library", "packed"), ("packed", "packedshort")]),
                   *contrast(new, "three", pairs + [("primitives", "raw"), ("raw", "basis"),
                                                   ("raw", "vetted"), ("basis", "vetted"),
                                                   ("basisshort", "vetted"), ("dense", "rebuild"),
                                                   ("rebuild", "basisshort"), ("dense", "basisshort")])]
    table(out / "pairs.tsv", "inputs cases before after n base solves base_wrong wrong gains losses both "
          "base_total total base_both cost_both gain_named gain_nested gained_ids lost_ids", comparisons)
    table(out / "draws.tsv", "inputs cases sampler draws base law_names minimum mean maximum at_least_as_good "
          "wrong_total law_cells min_cells avg_cells max_cells mean_bits selection same_classes size_mismatch",
          [*controls(draws, "two", "", "library"), *controls(new, "three", "basis", "basis")])
    print("Checked program and price parity across three versions on all five common arms.")
    print("Admitted", [e.split()[1] for e in vet])
    print(new.files["admission/select.log"].splitlines()[-2])
    print("Entire law matches", len(first.all - first.other), len(new.all - new.other))


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("results", type=Path)
    cli.add_argument("out", type=Path)
    options = cli.parse_args()
    analyze(options.results, options.out)
