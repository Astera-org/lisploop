"""Disentangle changing the search for an X5 learner from changing it at deployment.

Interim reports can use all four cN snapshots as soon as they have
finished. For an intermediate hour, also supply h01 for its cold control.
The full report checks process receipts, hourly boundaries and coverage.
"""
from argparse import ArgumentParser
from collections import defaultdict
from functools import partial
from pathlib import Path
from types import SimpleNamespace
import json
import runpy

HERE = Path(__file__).resolve().parent
P = runpy.run_path(str(HERE / "observed.py"))
C = runpy.run_path(str(HERE / "cross-report.py"))
G = runpy.run_path(str(HERE / "guidance.py"))
R, X, M = (C[k] for k in ("R", "X", "M"))
COLLISIONS = {"stream-00922", "stream-00985"}
FIELDS = ("opened", "paid", "selected", "tested", "hit", "unverified", "reviewed",
          "rival-cost", "retained", "stopped")
KEYS = P["CLOCK"] + P["WORK"]


def intermediate(t, path):
    """Verify a score file without a new cold price or dictionary removals."""
    info = json.loads((path / "score.json").read_text())
    totals = json.loads((path / "totals.json").read_text())
    assert not info["ablations"] and info["arms"] == sorted(row["arm"] for row in totals)
    entries = t["table"](path / "info/entries.tsv")
    active = t["expected_names"](entries, "full")
    keys = sorted(r["task"] for r in t["table"](path / "full/tasks.tsv"))
    assert len(keys) == len(set(keys)) == 2 * info.get("expressions", 240)
    views, setup = {}, {}
    for total in totals:
        name = total["arm"]
        root = path / name
        views[name] = G["read_control"](t, path, name, keys, entries)
        setup[name], = t["table"](root / "setup.tsv")
        assert t["names"](setup[name]["removed"]) == active - t["expected_names"](entries, name)
        assert total == t["SCORING"]["verified_report"](root)
        rows = list(views[name].values())
        assert len(rows) == len(t["table"](root / "tasks.tsv"))
        assert all(r["verdict"] in {"checked", "wrong", "miss"} for r in rows)
        for k in ("checked", "wrong"):
            assert total[k] == sum(r["verdict"] == k for r in rows)
        for k in ("search", "verification"):
            assert total[k] == t["total"](rows, k)
    return info, entries, views, setup


def account(t, rows, cost, mode, *, shared_rivals=False, **info):
    def demand(r, key):
        return int(r["d-" + key])

    for r in rows:
        assert all(demand(r, k) >= 0 for k in FIELDS)
        assert demand(r, "rival-cost") <= demand(r, "paid") <= int(r[cost])
        assert demand(r, "unverified") == 0
        assert demand(r, "stopped") <= demand(r, "reviewed")
        if mode != "select":
            assert demand(r, "selected") == 0
        if mode == "off":
            # In the frozen quotientCalls tree both searches record an
            # alternative on the current trace in the same diagnostic.
            via_call = shared_rivals and int(r["c-paid"]) > 0 and "c-retained" not in r
            assert all(demand(r, k) == 0 or (k == "retained" and via_call)
                       for k in FIELDS), r
    counts = {k: sum(demand(r, k) for r in rows) for k in FIELDS}
    affected = {k + "_rows": sum(bool(demand(r, k)) for r in rows)
                for k in ("opened", "selected", "hit", "reviewed", "retained")}
    return dict(info, mode=mode, n=len(rows), work=t["total"](rows, cost), **counts, **affected)


def meter(t, x, jobs, tables, tag):
    mode = "select" if tag == "i" else "off"
    key = dict(run=x.stats["run"], hour=x.stats["hour"])
    for category in ["all", *sorted({j["kind"] for j in jobs})]:
        sample = jobs if category == "all" else [j for j in jobs if j["kind"] == category]
        tables["inside"].append(account(t, sample, "cells", mode, job=category, **key))
    settings = {"no-requirements": "off", "select-inputs": "select", "guarded-requirements": "guarded"}
    for name, cases in sorted(x.arms.items()):
        tables["outside"].append(account(t, list(cases.values()), "search", settings.get(name, mode),
                                         arm=name, **key))


def fixed(rows):
    # Time, storage and the instance of the process may differ.
    return {k: {key: v for key, v in row.items() if key not in ("seconds", "cpu", "allocated")}
            for k, row in rows.items()}


def learner(t, opt, tag, seed, tables):
    args = dict(seed=seed, panel=24, batch=24, budget=5000000, trial=1000000, staged=False,
                transport=True, packed=True, split=True, joint=False, nominate_uses=False,
                acquisition="roots", admission="witness-first", confirm_model=False,
                sections="off", relations=False, rank_retries=False, select_inputs=tag == "i")
    def trace(x, jobs, rows):
        tables["first"].extend(C["stream_check"](t, jobs, rows, COLLISIONS,
                                                 run=x.stats["run"], hour=x.stats["hour"]))
        meter(t, x, jobs, tables, tag)
        x.off, x.on = ("full", "select-inputs") if tag == "t" else ("no-requirements", "full")
    return read_learner(t, opt, P, tag, seed, args, tables, trace)


def read_learner(t, opt, design, tag, seed, args, tables, observe):
    """Shared clock, work, process, score and journal checks with a study-specific reader."""
    run = opt.kernel / "gates/results" / f"{tag}{seed}"
    sc = t["SCORING"]
    fresh, code = sc["TRAIN"]["fingerprint"](SimpleNamespace(sbcl="sbcl", **args))
    assert fresh == (run / "manifest.json").read_text()
    repeats = list(R["resumed"](opt.evidence, run))
    keys = opt.keys or design["CLOCK"] + [k for k in design["WORK"] if (run / (k + ".sexp")).exists()]
    if not opt.keys:
        receipts = [json.loads(r) for r in (run / "process.jsonl").read_text().splitlines()]
        assert not receipts[-1]["status"] and len(receipts) == len(repeats) + 1
        for i, r in enumerate(receipts):
            assert r["resume"] == bool(i) and (i or r["heap_mib"] == 36000)
            assert r["seconds"] == 36000 and r["interval"] == 120 and not (r["steps"] or r["cells"])
            assert r["at_cells"] == list(design["MARKS"])
            tables["process"].append(dict(run=run.name, **r))
    result = {}
    for key in keys:
        arms = design["arms"](tag, key, sc)
        reader = None if "cold" in arms else partial(intermediate, t)
        x, jobs, rows = C["read_release"](t, run, key, args, code, repeats, tables, arms, reader=reader)
        observe(x, jobs, rows)
        result[key] = x
    last = max(result.values(), key=lambda x: x.stats["steps"])
    journal = last.jobs.read_bytes()
    for x in result.values():
        assert journal.startswith(x.jobs.read_bytes())
        if "cold" not in x.arms:
            x.arms["cold"] = result["h01"].arms["cold"]
    reference = fixed(last.arms["cold"])
    assert all(fixed(x.arms["cold"]) == reference for x in result.values())
    if not opt.keys:
        assert result["h10"].stats["steps"] == last.stats["steps"]
        assert all((k in keys) == (last.stats["work"] >= int(k[1:])) for k in design["WORK"])
    return result


def changed_examples(x, label, left, right, tables):
    for task, r in sorted(x.arms[right].items()):
        b = x.arms[left][task]
        if all(b[k] == r[k] for k in ("verdict", "status", "program")):
            continue
        def columns(prefix, row):
            return {prefix + k: row[k] for k in
                    ("verdict", "status", "winner", "search", "verification", "program",
                     "d-paid", "d-selected", "d-hit", "d-reviewed")}
        tables["changes"].append(dict(run=x.stats["run"], hour=x.stats["hour"], test=label, task=task,
                                      **columns("from_", b), **columns("to_", r)))


def comparisons(t, data, seed, index, tables):
    keys = sorted(set.union(*(set(s) for s in data.values())))
    base = next(iter(data["t"].values()))
    tasks = sorted(base.arms["full"])
    assert all(x.inputs == base.inputs and sorted(x.arms["full"]) == tasks
               for series in data.values() for x in series.values())
    samples, groups = t["clusters"](tasks, index), t["task_groups"](tasks, index)

    def pair(test, a, left, b, right, detailed=True):
        d = R["compare"](t, a, left, b, right, samples)
        info = dict(seed=seed, test=test, source=d["before"], h0=d["h0"], left=left,
                    destination=d["after"], h1=d["h1"], right=right)
        for group, ids in groups.items():
            if group != "all" and not detailed:
                continue
            q = M["paired"](t, a.arms[left], b.arms[right], ids, group=group, **info)
            if group == "all":
                result = b.arms[right]
                gains = [r for k, r in result.items()
                         if r["verdict"] == "checked" != a.arms[left][k]["verdict"]]
                tables["paired"].append(dict(seed=seed, test=test, **d, prior_checked=q["before"],
                                             prior_wrong=q["prior_wrong"], prior_paid=q["prior_paid"],
                                             fixed=q["fixed"], changed=q["changed"],
                                             gains_with_return=sum(int(r["d-hit"]) > 0 for r in gains),
                                             gains_with_selection=sum(int(r["d-selected"]) > 0 for r in gains)))
            else:
                tables["by-group"].append(q)
        return d

    for runs in data.values():
        for key, x in runs.items():
            focus = key in P["WORK"] or key in P["ENDPOINTS"]
            for test, left, right in (("enable", x.off, x.on), ("guard", x.off, "guarded-requirements"),
                                      ("choose", "guarded-requirements", x.on)):
                pair(test, x, left, x, right, focus)
                changed_examples(x, test, left, right, tables)
            pair("deployment", x, "cold", x, "full", focus)
            pair("library", x, "cold", x, "library", focus)
            pair("guidance", x, "library", x, "full", focus)
            for drop in G["ARMS"][1:]:
                pair("restore", x, drop, x, "full", False)
            if key.startswith("h") and key != "h01":
                pair("growth", runs["h01"], "full", x, "full", focus)
        left, right = P["WORK"]
        if left in runs and right in runs:
            pair("growth", runs[left], "full", runs[right], "full")

    for key in keys:
        if key not in data["t"] or key not in data["i"]:
            continue
        a, b = data["t"][key], data["i"][key]
        focus = key in P["WORK"] or key in P["ENDPOINTS"]
        pair("cold", a, "cold", b, "cold", focus)
        joint = pair("joint", a, "full", b, "full", focus)
        off = pair("train-off", a, a.off, b, b.off, focus)
        on = pair("train-on", a, a.on, b, b.on, focus)
        pair("train-guard", a, "guarded-requirements", b, "guarded-requirements", focus)
        # Preserve task-level contributions and reconcile their signs
        # with the paired summaries, which report savings as positive.
        totals = defaultdict(lambda: [0, 0, 0, 0])
        for task in tasks:
            p, q = a.arms[a.off][task], a.arms[a.on][task]
            r, s = b.arms[b.off][task], b.arms[b.on][task]
            for metric, fn in (("paid", t["paid"]), ("checked", lambda x: int(x["verdict"] == "checked")),
                               ("wrong", lambda x: int(x["verdict"] == "wrong"))):
                v, w, y, z = map(fn, (p, q, r, s))
                for column, value in enumerate((v, w, y, z)):
                    totals[metric][column] += value
                if not v == w == y == z:
                    tables["factorial"].append(dict(seed=seed, hour=key, task=task, metric=metric,
                                                    t_off=v, t_on=w, i_off=y, i_on=z,
                                                    change=z-v, interaction=z-y-w+v))
        for metric, (v, w, y, z) in totals.items():
            assert z == joint[metric] == on[metric] and y == off[metric]
            if metric == "paid":
                assert (v-z, v-y, w-z) == tuple(r["net_saved"] for r in (joint, off, on))
            elif metric == "checked":
                assert (z-v, y-v, z-w) == tuple(r["gains"]-r["losses"] for r in (joint, off, on))
            tables["paths"].append(dict(seed=seed, hour=key, metric=metric, t_off=v, t_on=w,
                                        i_off=y, i_on=z, total_change=z-v, train_off=y-v,
                                        train_on=z-w, serve_t=w-v, serve_i=z-y, interaction=z-y-w+v))


def report(o):
    t = runpy.run_path(str(o.kernel / "gates/x5-summary.py"))
    index = json.loads((t["SCORING"]["DATA"] / "index.json").read_text())
    tables = defaultdict(list)
    for seed in P["SEEDS"]:
        data = {tag: learner(t, o, tag, seed, tables) for tag in P["VARIANTS"]}
        comparisons(t, data, seed, index, tables)
    o.output.mkdir(parents=True)
    for name, rows in tables.items():
        if rows:
            X["save"](o.output / (name + ".tsv"), rows)


if __name__ == "__main__":
    p = ArgumentParser(description=__doc__)
    p.add_argument("kernel", type=Path, help="Restored v2 folder with the raw journals and scores")
    p.add_argument("output", type=Path, help="Fresh folder for all derived tables")
    p.add_argument("--evidence", type=Path, required=True, help="Recovery archive directory, if any")
    p.add_argument("--keys", nargs="+", choices=KEYS, help="Interim analysis of the listed releases only")
    opt = p.parse_args()
    if opt.keys and any(k.startswith("h") for k in opt.keys) and "h01" not in opt.keys:
        p.error("Include the first hour to price the marginal return")
    report(opt)
