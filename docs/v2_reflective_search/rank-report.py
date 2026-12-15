"""Verify the live retry trial and compare learning and service at fixed work."""
from argparse import ArgumentParser
from collections import defaultdict
from hashlib import sha256
from pathlib import Path
from types import SimpleNamespace
import json
import runpy

HERE = Path(__file__).resolve().parent
P = runpy.run_path(str(HERE / "ranking.py"))
C = runpy.run_path(str(HERE / "cross-report.py"))
ORDER = runpy.run_path(str(HERE / "retry-order.py"))
X, M, R = C["X"], C["M"], C["R"]
ARMS, SEEDS, MARKS = P["ARMS"], P["SEEDS"], P["MARKS"]


def verify_run(t, root, arm, seed):
    run = root / "gates/results" / f"{arm}-{seed}"
    flags = ARMS[arm]
    params = dict(seed=seed, panel=24, batch=24, budget=5000000, trial=1000000, staged=False,
                  transport="--transport" in flags, packed=True, split=True, joint=False, nominate_uses=False,
                  acquisition="roots", admission="witness-first", confirm_model=False,
                  sections="off", relations="--relations" in flags, rank_retries="--rank-retries" in flags)
    raw, identity = t["SCORING"]["TRAIN"]["fingerprint"](SimpleNamespace(sbcl="sbcl", **params))
    assert raw == (run / "manifest.json").read_text()
    return run, params, identity


def expressions(t, jobs, recovery):
    """Track identity by stream position. Two names can represent the same solved problem."""
    assert len(recovery) == 2061
    history = defaultdict(list)
    for r in jobs:
        if r["kind"] == "solve" and int(r["id"]) >= 61:
            i = int(r["id"])
            assert not history[i] or history[i][-1]["learned"] == "nil"
            history[i].append(r)
    outcomes = {}
    for i in range(61, len(recovery)):
        r = recovery[i]
        assert r["task"] == f"stream-{i-61:05d}" and int(r["id"]) == i
        seen = history.get(i, [])
        found = seen and seen[-1]["learned"] != "nil"
        if found:
            assert r["entry"] == seen[-1]["learned"] and r["wide"] in ("checked", "wrong")
        else:
            assert r["wide"] not in ("checked", "wrong")
        outcomes[i] = dict(visits=len(seen), status=r["wide"] if found else "miss",
                           active=(r["general"] == "1" or r["witness"] == "1"),
                           work=t["total"](seen, "cells"))
    return history, outcomes


def compute(t, run, key, settings, code, restarts, tables):
    release, jobs, recovery = C["read_release"](t, run, key, settings, code, restarts, tables, P["SCORING"])
    stats = release.stats
    suffix = (run / (key+".sexp")).read_bytes().split(b"\n; sha256 ")[0].rsplit(b" :retries ", 1)
    assert len(suffix) == 2 and suffix[-1].endswith(b")")
    extra = (len(suffix[-1])-len(b"nil)"))
    forecast = t["total"](jobs, "forecast")
    assert (forecast > 0) == (extra > 0) == settings["rank_retries"]
    history, outcomes = expressions(t, jobs, recovery)
    release.outcomes = outcomes
    assert sum(r["status"] == "checked" for r in outcomes.values()) == stats["stream"]
    stats.update(forecast=forecast, storage=extra, seen=len(history))
    labels = {"first": 1, "later": 2}
    for label, lower in labels.items():
        rows = [r for seq in history.values() for r in (seq[:1] if lower == 1 else seq[1:])]
        hits = [outcomes[int(r["id"])] for r in rows if r["learned"] != "nil"]
        stats[label+"_jobs"] = len(rows)
        stats[label+"_paid"] = t["total"](rows, "cells")
        for kind in ("checked", "wrong"):
            stats[label+"_"+kind] = sum(h["status"] == kind for h in hits)
    assert stats["first_checked"] + stats["later_checked"] == stats["stream"]
    assert stats["first_wrong"] + stats["later_wrong"] == stats["stream_wrong"]
    return release, jobs


def collect(t, root, arms, seeds, marks, dest, evidence, pack, tables):
    data = {}
    for arm in arms:
        for seed in seeds:
            run, params, code = verify_run(t, root, arm, seed)
            restarts = list(R["resumed"](evidence, run))
            keys = [f"c{n}" for n in marks]
            if pack or marks == list(MARKS):
                assert marks == list(MARKS)
                records = [json.loads(s) for s in (run / "process.jsonl").read_text().splitlines()]
                assert len(records) == 1 + len(restarts) and not records[-1]["status"]
                for r in records:
                    assert r["cells"] == MARKS[-1] and not r["seconds"] and not r["steps"]
                    assert r["at_cells"] == list(MARKS) and r["interval"] == 120
                    assert r["resume"] or r["heap_mib"] == 18000
                    tables["process"].append(dict(run=run.name, **r))
            previous = b""
            for key in keys:
                release, jobs = compute(t, run, key, params, code, restarts, tables)
                data[arm, seed, key] = release
                raw = release.jobs.read_bytes()
                assert raw.startswith(previous)
                previous = raw
            decisions = list(ORDER["measure"](run, jobs))
            assert decisions and sum(r["selected"] for r in decisions) == release.stats["later_jobs"]
            tables["choices"].extend(decisions)
            if pack:
                X["pack"](run, dest / (run.name+".tar.xz"), keys)
            print("verified", run.name, len(decisions), "queues", flush=True)
    return data

def compare_training(a, b, tables, **info):
    for cohort in ("all", "first-both", "revisited-both"):
        def member(i):
            n, m = a.outcomes[i]["visits"], b.outcomes[i]["visits"]
            return (cohort == "all" or (cohort == "first-both" and min(n, m) >= 1)
                    or (cohort == "revisited-both" and min(n, m) >= 2))

        ids = [i for i in a.outcomes if member(i)]
        def statuses(release):
            result = {}
            for i in ids:
                status = release.outcomes[i]["status"]
                if cohort == "first-both" and release.outcomes[i]["visits"] > 1:
                    status = "miss"
                result[i] = status
            return result

        old, new = statuses(a), statuses(b)
        row = dict(info, sample=cohort, n=len(ids))
        for verdict in ("checked", "wrong"):
            x = {i for i in ids if old[i] == verdict}
            y = {i for i in ids if new[i] == verdict}
            for k, v in (("prior",x), ("after",y), ("gained",y-x), ("lost",x-y)):
                row[k+"_"+verdict] = len(v)
        tables["population"].append(row)
    for i in a.outcomes:
        x, y = a.outcomes[i], b.outcomes[i]
        if x["status"] != y["status"] or x["active"] != y["active"]:
            tables["transitions"].append(dict(info, task=f"stream-{i-61:05d}",
                                              old=x["status"], new=y["status"],
                                              old_visits=x["visits"], new_visits=y["visits"],
                                              old_active=int(x["active"]), new_active=int(y["active"])))


def comparisons(t, data, tables):
    first = next(iter(data.values()))
    tasks = sorted(first.arms["cold"])
    assert len(tasks) == 480 and all(r.inputs == first.inputs for r in data.values())
    index = json.loads((t["SCORING"]["DATA"] / "index.json").read_text())
    sample = t["clusters"](tasks, index)
    groups = t["task_groups"](tasks, index)
    groups["without-match"] = [k for k in tasks if not k.endswith("-00055")]
    assert len(groups["without-match"]) == 478

    def contrast(test, a, left, b, right):
        row = R["compare"](t, a, left, b, right, sample)
        info = dict(test=test, seed=a.stats["seed"], key=a.stats["hour"],
                    source=a.stats["run"], destination=b.stats["run"], x=left, y=right)
        if test == "ordering" and left == "cold":
            assert row["net_saved"] == row["gains"] == row["losses"] == 0
            assert all(a.arms[left][k]["program"] == b.arms[right][k]["program"] for k in tasks)
        for label, ids in groups.items():
            stats = M["paired"](t, a.arms[left], b.arms[right], ids, group=label, **info)
            if label == "all":
                tables["paired"].append(dict(test=test, seed=info["seed"], **row,
                                             prior_checked=stats["before"], prior_wrong=stats["prior_wrong"],
                                             prior_paid=stats["prior_paid"], fixed=stats["fixed"],
                                             changed=stats["changed"]))
            else:
                tables["by-group"].append(stats)

    for (mode, seed, key), release in data.items():
        contrast("investment", release, "cold", release, "full")
        contrast("guidance", release, "library", release, "full")
        other = {"plain":"ranked", "both":"both-ranked"}.get(mode)
        if other:
            ranked = data[other, seed, key]
            info = dict(seed=seed, regime=mode, key=key)
            compare_training(release, ranked, tables, **info)
            for score_arm in P["SCORING"]:
                contrast("ordering", release, score_arm, ranked, score_arm)


def main(o):
    tools = runpy.run_path(str(o.kernel / "gates/x5-summary.py"))
    o.dest.mkdir(parents=True)
    tables = defaultdict(list)
    arms = list(ARMS) if not o.plain_only else ["plain", "ranked"]
    marks = sorted(set(o.marks))
    if o.pack:
        assert marks == list(MARKS) and not o.plain_only
    data = collect(tools, o.kernel, arms, SEEDS, marks, o.dest, o.evidence or o.dest, o.pack, tables)
    comparisons(tools, data, tables)
    for name, rows in tables.items():
        X["save"](o.dest / (name+".tsv"), rows)
    if o.pack:
        with (o.dest / "SHA256SUMS").open("w") as out:
            for path in sorted(o.dest.iterdir()):
                if path.suffix in (".tsv", ".xz"):
                    print(sha256(path.read_bytes()).hexdigest(), " "+path.name, file=out)


if __name__ == "__main__":
    cli = ArgumentParser(description=__doc__)
    cli.add_argument("kernel", type=Path)
    cli.add_argument("dest", type=Path)
    cli.add_argument("--evidence", type=Path)
    cli.add_argument("--marks", type=int, nargs="+", choices=MARKS, default=list(MARKS))
    cli.add_argument("--plain-only", action="store_true")
    cli.add_argument("--pack", action="store_true")
    main(cli.parse_args())
