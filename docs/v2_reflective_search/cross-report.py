"""Pair the crossed X5 runs at the first job past each time or work limit.

Report the relation change in both training environments and at fixed
service settings, with the same bootstrap and accounting as returns.py.
The hours and cell limits are repeated observations of a single journal.
"""
from argparse import ArgumentParser
import json
from pathlib import Path
import runpy
from types import SimpleNamespace

HERE = Path(__file__).resolve().parent
CONFIG = runpy.run_path(str(HERE / "replica.py"))
M = runpy.run_path(str(HERE / "inference.py"))
R = runpy.run_path(str(HERE / "returns.py"))
X = R["X5"]
COLLISION = {"stream-01025", "stream-00247"}
HOURS = ["h01", "h10"]
LIMITS = [f"c{n}" for n in CONFIG["MARKS"]]


def stream_check(t, jobs, rows, collisions=COLLISION, **info):
    """Exclude potential training overlaps on the second probe as a sensitivity check."""
    first = {}
    assert len(rows) == 2061 and collisions <= {r["task"] for r in rows}
    for event in jobs:
        if event["kind"] == "solve" and int(event["id"]) >= 61:
            first.setdefault(int(event["id"]), event)
    for exclude in (False, True):
        batch = {i: r for i, r in first.items() if not (exclude and rows[i]["task"] in collisions)}
        hits = [i for i, r in batch.items() if r["learned"] != "nil"]
        assert all(int(rows[i]["id"]) == i and int(r["budget"]) == 5000000 for i, r in batch.items())
        assert all(batch[i]["learned"] == rows[i]["entry"] and rows[i]["wide"] in ("checked", "wrong")
                   for i in hits)
        checked = [i for i in hits if rows[i]["wide"] == "checked"]
        yield dict(info, filter="exclude" if exclude else "all", n=len(batch),
                   checked=len(checked), wrong=len(hits)-len(checked), paid=t["total"](batch.values(), "cells"),
                   checked_relation=sum(batch[i]["winner"] == "observation" for i in checked))


def snapshot(t, run, key, args, code, restarts, tables):
    change = "no-relations" if args["relations"] else "relations"
    controls = {"cold", "full", change, *CONFIG["GUIDANCE"]}
    if key in HOURS:
        controls.update(t["SCORING"]["ARMS"])
        controls.add("rebuild")
        if args["transport"]:
            controls.update(("no-order", "no-degree"))
    release, jobs, recovery = read_release(t, run, key, args, code, restarts, tables, controls)
    tables["first"].extend(stream_check(t, jobs, recovery, run=run.name, hour=key))
    release.off, release.on = ("no-relations", "full") if args["relations"] else ("full", "relations")
    return release


def read_release(t, run, key, args, code, restarts, tables, controls, *, reader=None):
    path, full, spec = X["check_score"](run, key, code, t)
    _, items, arms, setup = (reader or t["load_score"])(path)
    assert spec["settings"] == args and spec["ablations"] == (key in HOURS)
    assert sorted(controls) == spec["arms"] and arms["full"] == full
    jobs = t["table"](path / "info/jobs.tsv")
    recovery = t["table"](path / "info/recovery.tsv")
    last, prev = jobs[-1], jobs[-2]
    work = int(last["total"])
    wall = t["real"](last["wall"])
    assert len(jobs) == int(last["step"]) and work == t["total"](jobs, "cells")
    assert int(last["definitions"]) == len(items) and int(last["active"]) == t["total"](items, "active")
    if key.startswith("h"):
        assert t["real"](prev["wall"]) < 3600 * int(key[1:]) <= wall
    else:
        assert int(prev["total"]) < int(key[1:]) <= work
    discarded = [e for e in restarts if e["checkpoint"] < len(jobs)]
    catalog, stream = recovery[:61], recovery[61:]
    assert all(not r["task"].startswith("stream-") for r in catalog)
    assert all(r["task"].startswith("stream-") for r in stream)
    checked = [r for r in catalog if r["held"] == r["wide"] == "checked"]
    assert len(catalog) == 61 and sum(int(r["pinned"]) for r in catalog) == 51
    stats = dict(run=run.name, hour=key, seed=args["seed"], steps=len(jobs),
                 preceding=int(prev["total"]), work=work, last_kind=last["kind"], last_work=last["cells"],
                 wall=wall, cpu=round(sum(t["real"](r["cpu"]) for r in jobs), 6),
                 extra_known=sum(e["cells"]+e["reload"] for e in discarded),
                 restore=int(setup["full"]["restore-cells"]), active=last["active"],
                 archived=len(items), pinned=sum(int(r["pinned"]) for r in checked), catalog=len(checked),
                 catalog_wrong=sum("wrong" in (r["wide"], r["held"]) for r in catalog),
                 stream=sum(r["wide"] == "checked" for r in stream),
                 stream_wrong=sum(r["wide"] == "wrong" for r in stream),
                 catalog_deployed=sum("1" in (r["general"], r["witness"]) for r in checked),
                 stream_deployed=sum("1" in (r["general"], r["witness"]) and r["wide"] == "checked"
                                     for r in stream),
                 observation_wins=sum(j["winner"] == "observation" for j in jobs))
    for field in ("solve", "validation", "verify", "record", "oracle", "vocabulary", "price-hit", "price-miss"):
        stats[field] = t["total"](jobs, field)
    tables["training"].append(stats)
    for name in sorted(controls):
        tables["evaluation"].append(M["totals"](t, arms[name], setup[name], run=run.name, hour=key, arm=name))
    # Only the common arms are used in between-run contrasts. The hourly
    # reports and returns.py also check the per-definition interventions.
    release = SimpleNamespace(stats=stats, arms={a: arms[a] for a in controls},
                              inputs=spec["inputs"], jobs=path / "info/jobs.tsv")
    return release, jobs, recovery


def learner(t, opt, tag, seed, tables):
    run = opt.kernel / "gates/results" / (tag + str(seed))
    raw = (run / "manifest.json").read_text()
    params = dict(seed=seed, panel=24, batch=24, budget=5000000, trial=1000000, staged=False,
                  transport=tag in "tu", packed=True, split=True, joint=False, nominate_uses=False,
                  acquisition="roots", admission="witness-first", confirm_model=False,
                  sections="off", relations=tag in "ru")
    fresh, code = t["SCORING"]["TRAIN"]["fingerprint"](SimpleNamespace(sbcl="sbcl", **params))
    assert raw == fresh
    restarts = list(R["resumed"](opt.evidence, run))
    keys = opt.keys
    if not keys:
        receipts = [json.loads(r) for r in (run / "process.jsonl").read_text().splitlines()]
        assert not receipts[-1]["status"] and len(restarts) == len(receipts)-1
        for r in receipts:
            assert r["seconds"] == 36000 and not r["steps"] and not r["cells"]
            assert r["at_cells"] == CONFIG["MARKS"] and r["interval"] == 120
            assert r["resume"] or r["heap_mib"] == 36000
            tables["process"].append(dict(run=run.name, **r))
        keys = HOURS + [k for k in LIMITS if (run / (k + ".sexp")).exists()]
    releases = {k: snapshot(t, run, k, params, code, restarts, tables) for k in keys}
    last = max(releases.values(), key=lambda x: x.stats["steps"])
    journal = last.jobs.read_bytes()
    assert all(journal.startswith(x.jobs.read_bytes()) for x in releases.values())
    if not opt.keys:
        assert all((k in keys) == (last.stats["work"] >= int(k[1:])) for k in LIMITS)
        assert releases["h10"].stats["steps"] == last.stats["steps"]
    return releases


def report(opt):
    t = runpy.run_path(str(opt.kernel / "gates/x5-summary.py"))
    index = json.loads((t["SCORING"]["DATA"] / "index.json").read_text())
    tables = {name: [] for name in ("training", "first", "process", "evaluation", "paired", "by-group")}
    for seed in CONFIG["CROSS_SEEDS"]:
        data = {tag: learner(t, opt, tag, seed, tables) for tag in CONFIG["CROSS"]}
        keys = sorted(set.union(*(set(s) for s in data.values())))
        base = next(iter(data["p"].values()))
        tasks = sorted(base.arms["full"])
        assert all(x.inputs == base.inputs and sorted(x.arms["full"]) == tasks
                   for run in data.values() for x in run.values())
        samples = t["clusters"](tasks, index)
        # An aborted control exposed one problem while diagnosing the
        # invalid recurrence. Keep the primary comparison unchanged.
        groups = t["task_groups"](tasks, index)
        groups["without-debug-task"] = [k for k in tasks if k != "transfer-00129"]
        groups["without-debug-pair"] = [k for k in tasks if not k.endswith("-00129")]
        assert len(groups["without-debug-task"]) == 479 and len(groups["without-debug-pair"]) == 478

        def pair(test, a, left, b, right):
            row = R["compare"](t, a, left, b, right, samples)
            info = dict(seed=seed, test=test, source=row["before"], h0=row["h0"], left=left,
                        destination=row["after"], h1=row["h1"], right=right)
            for group, ids in groups.items():
                result = M["paired"](t, a.arms[left], b.arms[right], ids, group=group, **info)
                if group == "all":
                    tables["paired"].append(dict(seed=seed, test=test, **row,
                                                 prior_checked=result["before"], prior_wrong=result["prior_wrong"],
                                                 prior_paid=result["prior_paid"], fixed=result["fixed"],
                                                 changed=result["changed"], new_observation=result["new_observation"],
                                                 improves=int(row["qualified"] and row["net_saved"] > 0)))
                else:
                    tables["by-group"].append(result)

        for runs in data.values():
            for x in runs.values():
                pair("toggle", x, x.off, x, x.on)
                pair("library", x, "cold", x, "library")
                pair("guidance", x, "library", x, "full")
                pair("deployment", x, "cold", x, "full")
            for first, last in (HOURS, LIMITS):
                if first in runs and last in runs:
                    for name in ("full", "library"):
                        pair("growth", runs[first], name, runs[last], name)
        for key in keys:
            for prior, later in (("t", "u"), ("p", "r"), ("p", "t"), ("r", "u")):
                if key not in data[prior] or key not in data[later]:
                    continue
                a, b = data[prior][key], data[later][key]
                test = "relations" if later in "ru" and prior in "pt" else "transport"
                for name in ("cold", "full", "library"):
                    pair(test, a, name, b, name)
                if test == "relations":
                    for mode in ("off", "on"):
                        pair("training-" + mode, a, getattr(a, mode), b, getattr(b, mode))
    opt.out.mkdir(parents=True)
    for name, rows in tables.items():
        if rows:
            X["save"](opt.out / (name + ".tsv"), rows)


if __name__ == "__main__":
    p = ArgumentParser(description=__doc__)
    p.add_argument("kernel", type=Path)
    p.add_argument("out", type=Path)
    p.add_argument("--evidence", type=Path, default=HERE / "results/cross")
    p.add_argument("--keys", nargs="+", choices=HOURS+LIMITS, help="Interim analysis of the listed releases only")
    report(p.parse_args())
