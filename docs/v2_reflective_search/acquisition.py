"""Verify staged training and compare paid acquisition policies.

Requires a restored gradedPolicy tree. Reads no third-pass examples.
Input can be the six training directories or their six packed archives.
"""

import argparse
import csv
from itertools import groupby
import json
from pathlib import Path
import runpy
import subprocess
import tarfile
from tempfile import TemporaryDirectory
from types import SimpleNamespace

HERE = Path(__file__).resolve().parent
REPORT = runpy.run_path(str(HERE / "x5-reports.py"))
RESTART = runpy.run_path(str(HERE / "check_resume.py"))
CURR = runpy.run_path(str(HERE / "curriculum.py"))
POLICIES = dict(j="standard", r="roots", a="adaptive")
KEYS = [f"{mode}{seed}" for seed in (1877, 6217) for mode in POLICIES]


def get_run(data, key, work):
    here = data / key
    if (here / "state.sexp").exists():
        return here
    dest = work / key
    with tarfile.open(data / (key + ".tar.xz")) as tar:
        allowed = {"state.sexp", "pass1.sexp", "events.sexp", "manifest.json", "process.jsonl"}
        for name in allowed:
            with tar.extractfile(name) as f:
                dest.mkdir(exist_ok=True)
                (dest / name).write_bytes(f.read())
    return dest


def info(run, kernel, key, dest):
    train = runpy.run_path(str(kernel / "gates/x5.py"))
    raw = (run / "manifest.json").read_text()
    params = json.loads(raw)["settings"]
    fresh, code = train["fingerprint"](SimpleNamespace(sbcl="sbcl", **params))
    assert raw == fresh
    assert params == dict(batch=24, budget=5000000, joint=True, nominate_uses=False, packed=True,
                          panel=24, seed=int(key[1:]), staged=True, transport=False, trial=1000000,
                          acquisition=POLICIES[key[0]])
    state = run / "state.sexp"
    e = run / "events.sexp"
    end = train["verify_checkpoint"](state)
    prefix = train["verify_checkpoint"](run / "pass1.sexp")
    assert prefix < end == e.stat().st_size and b" :stage :complete " in state.read_bytes()
    first = e.read_bytes()[:prefix].count(b"\n")
    dest.mkdir()
    subprocess.run(["sbcl", "--dynamic-space-size", "6000", "--script", "gates/x5-score.lisp",
                    state, code, str(dest) + "/", "info", "-", "0", "1", "0", "0", "0"],
                   cwd=kernel, check=True)
    def read(name):
        with (dest / (name + ".tsv")).open() as f:
            return list(csv.DictReader(f, delimiter="\t"))
    jobs = read("jobs")
    CURR["exposure"](jobs[:first], True)
    CURR["exposure"](jobs, False)
    assert len(jobs) == int(jobs[-1]["step"])
    return jobs, first, read("recovery"), read("entries")


def groups(rows, key):
    return ((kind, list(v)) for kind, v in groupby(sorted(rows, key=key), key=key))


def price(rows, name="cells"):
    return sum(int(row[name]) for row in rows)


def summarize(key, jobs, first, recovery, entries, out):
    seed, mode = key[1:], POLICIES[key[0]]
    outphase = jobs[first:]
    stream = [r for r in outphase if r["kind"] == "solve"]
    by_id = {r["id"]: r for r in recovery}
    deps = {row["name"]: row["deps"] for row in entries}
    wide = set()
    for r in stream:
        item = by_id[r["id"]]
        assert item["entry"] == r["learned"]
        assert (r["status"] == "consistent") == (item["wide"] != "missing")
        if item["wide"] == "checked":
            wide.add(r["id"])
        if mode == "standard":
            assert r["regime"] == "active"
        else:
            assert set(r["options"].split(",")) == {"plain", "active", "explore", "used", "roots"}
            assert r["regime"] in r["options"].split(",")
            if mode == "roots":
                assert r["regime"] == "roots"
        assert int(r["budget"]) == 5000000
    def summarize_trials(rows):
        hit = [r for r in rows if r["status"] == "consistent"]
        return dict(attempts=len(rows), accepted=len(hit), wide=sum(r["id"] in wide for r in hit),
                    failed_check=sum(r["status"] == "failed-check" for r in rows),
                    dependencies=sum(bool(deps[r["learned"]]) for r in hit),
                    winners=sum(r["winner"] == "witness" for r in hit),
                    acquisition=price(rows), oracle=price(rows, "oracle"), selector=price(rows, "estimate"),
                    selection_graph=price(rows, "dependency"), witness=price(rows, "witness-cells"))
    base = dict(seed=seed, policy=mode)
    out["summary"].append(dict(**base, **summarize_trials(stream), catalog=price(jobs[:first]),
                               stream=price(outphase), total=price(jobs),
                               active=jobs[-1]["active"], definitions=jobs[-1]["definitions"],
                               cpu=round(sum(float(r["cpu"].replace("d", "e")) for r in jobs), 3)))
    for k, rows in groups(outphase, lambda r: r["kind"]):
        out["jobs"].append(dict(**base, work=k, count=len(rows), cells=price(rows)))
    for k, rows in groups(stream, lambda r: r["regime"]):
        out["modes"].append(dict(**base, action=k, **summarize_trials(rows)))
    for i in range(0, len(stream), 48):
        out["progress"].append(dict(**base, seen=i+48, **summarize_trials(stream[i:i+48])))
    for k, rows in groups(stream, lambda r: r["winner"]):
        out["winners"].append(dict(**base, winner=k, **summarize_trials(rows)))
    return [q["id"] for q in stream], wide


def run(args):
    out = {k: [] for k in ("summary", "jobs", "modes", "progress", "winners", "paired")}
    args.out.mkdir(parents=True)
    if args.pack:
        args.pack.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory() as tmp:
        work = Path(tmp)
        old = work / "prior"
        old.mkdir()
        for key in KEYS:
            src = get_run(args.data.resolve(), key, work)
            jobs, first, rec, entries = info(src, args.kernel.resolve(), key, work / (key + "-tally"))
            ids, wide = summarize(key, jobs, first, rec, entries, out)
            events = RESTART["canonicalized"](src / "events.sexp")
            if key.startswith("j"):
                baseline = get_run(args.prior.resolve(), key, old)
                prior = RESTART["canonicalized"](baseline / "events.sexp")
                if events != prior:
                    raise ValueError("Standard schedule changed for " + key)
                catalog, standard, order = events[:first], wide, ids
                print(f"{key} reproduced all {len(prior)} events after timing and memory fields were dropped.")
            assert events[:first] == catalog and ids == order
            out["paired"].append(dict(seed=key[1:], policy=POLICIES[key[0]], prior=len(standard),
                                      common=len(standard & wide), gains=len(wide - standard),
                                      losses=len(standard - wide)))
            if args.pack:
                REPORT["pack"](src, args.pack / (key + ".tar.xz"), ["pass1", "state"], training_only=True)
    for k, rows in out.items():
        REPORT["save"](args.out / (k + ".tsv"), rows)
    print((args.out / "summary.tsv").read_text())


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("data", type=Path)
    cli.add_argument("out", type=Path)
    cli.add_argument("--kernel", type=Path, required=True)
    cli.add_argument("--prior", type=Path, default=HERE / "results/graded")
    cli.add_argument("--pack", type=Path)
    run(cli.parse_args())
