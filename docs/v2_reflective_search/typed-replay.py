"""Replay the integrated grammar on the earlier development populations.

The release can change work even for an identical answer. Use paired
controls from the release and report the differences from the prototype.
"""
from argparse import ArgumentParser
from collections import defaultdict
from pathlib import Path
import runpy

HERE = Path(__file__).resolve().parent
sel = runpy.run_path(str(HERE / "selection.py"))
feedback = runpy.run_path(str(HERE / "selection-feedback.py"))
j, read, write, compare = (sel[k] for k in ("j", "read", "write", "compare"))
arms = ["off", "strict", "guarded", "joint", "select"]
methods = arms[2:]
previous = sel["T"] / "rivals"
pairs = [("off", m) for m in arms] + [(m, "select") for m in arms[1:-1]] + [("review", "select")]


def public(f, names):
    data = defaultdict(dict)
    for r in read(f):
        k, m = (r["i"], r["name"]), r["method"]
        assert m not in data[k]
        assert r["d-unverified"] == "0" and r["verdict"] != "defect"
        assert 0 <= int(r["d-paid"]) <= int(r["work"]) <= min(3_000_000, int(r["paid"]))
        if m in names:
            data[k][m] = r
    assert data and all(list(row) == names for row in data.values())
    return data


def combine(data, old, labels, results, changes):
    assert data.keys() == old.keys()
    for key, row in sorted(data.items()):
        compare(results, changes, labels(*key), {**row, "review": old[key]["review"]}, pairs)


def summarize(out, prior):
    results, changes = defaultdict(list), []
    rival_arms = runpy.run_path(str(HERE / "rival-study.py"))["arms"]
    for name, (_, n, _) in sel["panels"].items():
        def labels(kind, i):
            group = [name + "/" + kind]
            if name == "selectors":
                group.append(group[0] + "/" + ("first", "second", "ambient", "shifted")[(i-1)//32])
            return group
        data = j["cases"](out / name, arms, name, n)
        old = j["cases"](prior / name, rival_arms, name, n)
        combine(data, old, labels, results, changes)
    sel["summary"](out, results, changes, False)
    results, changes = defaultdict(list), []
    files = sorted((out / "public").glob("*.tsv"))
    assert len(files) == 8
    for f in files:
        data = public(f, arms)
        old = public(prior / "public" / f.name, ["review"])
        combine(data, old, lambda *_: [f.stem, "all"], results, changes)
    assert len(results["all", "off", "select"]) == 2974
    sel["summary"](out, results, changes, True)
    for filename in ("counts.tsv", "branches.tsv"):
        rows = read(out / filename)
        keys = lambda r: (r["name"], r["cap"], r["mode"])
        for m in arms:
            assert [keys(r) for r in rows if r["method"] == m] == [
                keys(r) for r in read(prior / filename) if r["method"] == "review"]
        for r in rows:
            if r["mode"] == "counterexample":
                assert int(r["work"]) <= int(r["cap"])
                if r["status"] == "consistent":
                    assert r["pool"] == r["pool-ok"]


def main(o):
    out = o.folder.resolve()
    if o.feedback:
        if o.tree:
            feedback["run"](o.tree.resolve(), out, o.jobs, arms=methods)
        feedback["verify"](out, arms=methods)
    else:
        if o.tree:
            sel["rerun"](o.tree.resolve(), out, o.jobs, arms, arms, arms, check=False)
        summarize(out, o.previous)


if __name__ == "__main__":
    p = ArgumentParser(description=__doc__)
    p.add_argument("folder", type=Path)
    p.add_argument("--previous", type=Path, default=previous)
    p.add_argument("--tree", type=Path)
    p.add_argument("--jobs", type=int, default=4)
    p.add_argument("--feedback", action="store_true")
    main(p.parse_args())
