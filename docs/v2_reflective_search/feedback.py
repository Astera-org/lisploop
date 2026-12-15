"""Verify finite queries and compare them on the fresh, disjoint checks."""
import argparse
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
import csv
import json
import lzma
from pathlib import Path
import re
import runpy
import subprocess

HERE = Path(__file__).resolve().parent
helper = runpy.run_path(str(HERE / "responses.py"))
table, keys = helper["table"], helper["KEYS"]
MODES = ["blind", "total", "single", "sequential", "counterexample", "batch", "carry"]
CAP = 3_000_000


def load(path):
    with lzma.open(path, "rt") as f:
        return list(csv.DictReader(f, delimiter="\t"))


def run(state, args):
    file = Path(f"{args.prefix}-{state}.tsv")
    if args.run:
        command = ["sbcl", "--dynamic-space-size", "6000", "--script", HERE / "feedback.lisp", state,
                   args.states / state / "h01.sexp", args.data.with_suffix(".sexp"), str(CAP), *MODES]
        with file.open("x") as out, file.with_suffix(".err").open("x") as log:
            subprocess.run(command, stdout=out, stderr=log, cwd=args.run, check=True)
    assert not file.with_suffix(".err").read_bytes()
    with file.open() as f:
        rows = list(csv.DictReader(f, delimiter="\t"))
    assert all(r["state"] == state for r in rows)
    return rows


def questions(r):
    return list(map(int, re.findall(r"\d+", r["added"])))


def validate(r):
    method = r["mode"]
    assert method in MODES
    assert 0 <= int(r["search"]) + int(r["oracle"]) <= int(r["work"]) <= CAP
    q = questions(r)
    assert 0 <= len(q) == len(set(q)) <= 7 and all(i < 32 for i in q)
    if method == "sequential":
        assert q == list(range(len(q)))
    if method in ("blind", "total", "single"):
        assert not q
    if method in ("blind", "total"):
        assert int(r["oracle"]) == 0
    assert 1 <= int(r["rounds"]) <= 1 + len(q)
    assert (r["winner"] != "reconsider" or method == "carry")
    accepted = r["status"] == ("solved" if method in ("blind", "total") else "consistent")
    assert accepted == (r["program"] != "nil") == (int(r["judge"]) > 0) == (int(r["oldjudge"]) > 0)
    for key in ("truth", "prior"):
        assert accepted == (r[key] in ("checked", "wrong"))


def summarize(source, method, runs):
    rows = [a[method] for a in runs]
    def successes(mode):
        return {i for i, a in enumerate(runs) if a[mode]["truth"] == "checked"}
    good = successes(method)
    result = dict(group=source, mode=method, n=len(rows), right=len(good),
                  wrong=sum(r["truth"] == "wrong" for r in rows),
                  prior_right=sum(r["prior"] == "checked" for r in rows),
                  prior_wrong=sum(r["prior"] == "wrong" for r in rows),
                  queries=sum(len(questions(r)) for r in rows),
                  cutoff=sum(r["status"] == "budget" for r in rows),
                  retained=sum(r["winner"] == "reconsider" for r in rows))
    for key in ("work", "search", "oracle", "judge", "oldjudge", "rounds"):
        result[key] = sum(int(r[key]) for r in rows)
    for baseline in ("blind", "single", "sequential", "batch"):
        before = successes(baseline)
        result["gain_" + baseline] = len(good-before)
        result["loss_" + baseline] = len(before-good)
    result["changed_questions"] = sum(r["added"] != a["batch"]["added"] for r, a in zip(rows, runs))
    result["common_blind"] = sum(int(runs[i]["blind"]["work"]) for i in good & successes("blind"))
    result["common_here"] = sum(int(runs[i][method]["work"]) for i in good & successes("blind"))
    return result


def main(a):
    meta = json.loads(a.data.with_suffix(".json").read_text())
    assert len(meta) == 288
    with ThreadPoolExecutor(max_workers=a.jobs) as pool:
        records = [r for block in pool.map(lambda key: run(key, a), keys) for r in block]
    index, baseline = {}, {}
    for source, release in (("earlier", "observed"), ("fresh", "rfresh")):
        for r in load(a.results / release / "probes.tsv.xz"):
            if r["mode"] == "site":
                baseline[source, r["state"], r["id"]] = r
    for r in records:
        validate(r)
        key = r["state"], r["id"], r["mode"]
        assert key not in index
        index[key] = r
    assert len(index) == len(keys) * len(meta) * len(MODES)
    output, examples, groups = [], [], defaultdict(list)
    for state in keys:
        for k, m in enumerate(meta):
            assert m["id"] == k
            runs = {name: index[state, f"orders-{k:05d}", name] for name in MODES}
            ref = baseline[m["group"], state, f'orders-{m["prior"]:05d}']
            if runs["blind"]["status"] != "budget":
                assert runs["blind"]["prior"] == (ref["truth"] if ref["truth"] != "miss" else "missing")
                if ref["review"] == "solved":
                    assert runs["blind"]["program"] == ref["program"]
            if runs["single"]["program"] != "nil":
                assert runs["single"]["program"] == runs["blind"]["program"]
            groups["all"].append(runs)
            groups[m["group"]].append(runs)
            for method, r in runs.items():
                entry = dict(**r, group=m["group"], task=m["prior"], recipe=m["recipe"])
                output.append(entry)
                if m["group"] == "earlier" and m["prior"] in (139, 270, 333):
                    examples.append(entry)
    totals = [summarize(g, mode, group) for g, group in groups.items() for mode in MODES]
    a.output.mkdir(exist_ok=True, parents=True)
    table(a.output / "pairs.tsv.xz", output)
    table(a.output / "sensitivity.tsv", examples)
    table(a.output / "summary.tsv", totals)
    if a.compare:
        for file in ("pairs.tsv.xz", "sensitivity.tsv", "summary.tsv"):
            def read(folder):
                if file.endswith(".xz"):
                    return load(folder / file)
                with (folder/file).open() as f:
                    return list(csv.DictReader(f, delimiter="\t"))
            assert helper["comparable"](read(a.compare)) == helper["comparable"](read(a.output))


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    for arg in ("data", "prefix", "results", "output"):
        cli.add_argument(arg, type=lambda s: Path(s).resolve())
    cli.add_argument("--run", type=Path)
    cli.add_argument("--states", type=Path)
    cli.add_argument("--jobs", type=int, default=4)
    cli.add_argument("--compare", type=Path)
    main(cli.parse_args())
