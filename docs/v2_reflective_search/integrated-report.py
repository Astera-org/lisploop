"""Audit the learned-argument experiment from frozen states and raw scores.

The learner is a factorial even if it never deploys an open operation.
Separate that intention-to-treat comparison from the effect of allowing
one more consumer of an unchanged library. Each resampling unit is a
pair of tasks with the same generator, under different input laws.
"""
from argparse import ArgumentParser
from collections import Counter, defaultdict
from pathlib import Path
from tempfile import TemporaryDirectory
import json
import runpy
import subprocess

HERE = Path(__file__).resolve().parent
P = runpy.run_path(str(HERE / "integrated.py"))
A = runpy.run_path(str(HERE / "admission-run.py"))
L = runpy.run_path(str(HERE / "unseen-choices.py"))
O = runpy.run_path(str(HERE / "observed-report.py"))
X, R, M = (O[k] for k in ("X", "R", "M"))
FIELDS = ("plans", "opened", "paid", "tested", "observed", "closed", "held", "cutoff",
          "unverified", "separate", "extra", "interrupted")
KEYS = P["CLOCK"] + P["WORK"]
ROOTS = ("scan", "fold", "tabulate", "where")


def inventory(t, kernel, run, keys):
    """Read the actual entry metadata. An origin of HOF alone is ambiguous."""
    out = defaultdict(dict)
    with TemporaryDirectory() as tmp:
        file = Path(tmp) / "entries.tsv"
        paths = [run.resolve() / (key + ".sexp") for key in keys]
        for p in paths:
            t["SCORING"]["TRAIN"]["verify_checkpoint"](p)
        subprocess.run(["sbcl", "--dynamic-space-size", "8000", "--script",
                        HERE / "functions-inventory.lisp", file, *paths], cwd=kernel, check=True)
        for row in t["table"](file):
            group = out[row["hour"]]
            assert row["name"] not in group
            group[row["name"]] = row
    assert set(out) == set(keys)
    return out


def meter(t, rows, cost, demand, mode, **info):
    # The early schema cannot disambiguate same-trace alternatives
    # if both consumers ran on a task. Keep the observed total.
    historical = all("c-retained" not in r for r in rows)
    assert historical or all("c-retained" in r for r in rows)
    d = O["account"](t, rows, cost, demand, shared_rivals=historical and mode!="off")
    fields = FIELDS if historical else (*FIELDS,"retained","projection","disproved")
    def field(r, key):
        return int(r["c-" + key])
    for r in rows:
        assert all(field(r, k) >= 0 for k in fields)
        if not historical:
            assert field(r,"projection") <= field(r,"paid")
            assert field(r,"disproved") <= field(r,"opened")
            assert not field(r,"retained") or field(r,"paid")>0
        assert field(r, "unverified") == 0
        assert field(r, "separate") <= field(r, "paid")
        assert field(r, "paid") + int(r["d-paid"]) <= int(r[cost])
        if mode == "off":
            assert all(field(r, k) == 0 for k in fields)
        if mode != "branch":
            assert field(r, "separate") == field(r, "extra") == field(r, "interrupted") == 0
    values = {k: sum(field(r, k) for r in rows) for k in fields}
    return dict(info, mode=mode, n=len(rows), total=t["total"](rows, cost),
                demand=demand, d_paid=d["paid"], d_selected=d["selected"], d_hit=d["hit"],
                shared_retained=d["retained"] if historical else "",
                paid_rows=sum(int(r["c-paid"]) > 0 for r in rows), **values)


def retained(t, x, entries, jobs, recovery, tables, key, stream):
    assert len(recovery) == 61 + stream
    first, results = {}, {}
    uses = Counter()
    names = t["names"]
    for j in jobs:
        if j["kind"] != "solve":
            continue
        i = int(j["id"])
        assert int(recovery[i]["id"]) == i
        if i >= 61:
            assert recovery[i]["task"] == f"stream-{i-61:05d}"
            assert int(j["budget"]) in (5000000, 20000000, 80000000, 250000000)
            assert int(first.setdefault(i, j)["budget"]) == 5000000
        if j["learned"] != "nil":
            assert recovery[i]["entry"] == j["learned"] and recovery[i]["wide"] in ("checked", "wrong")
            results[i] = j
    for i, j in results.items():
        if recovery[i]["wide"] == "checked":
            uses.update(names(entries[j["learned"]]["deps"]))
    for group, events in (("first", {i: j for i, j in first.items() if j["learned"] != "nil"}),
                          ("catalog", {i: j for i, j in results.items() if i < 61}),
                          ("stream", {i: j for i, j in results.items() if i >= 61})):
        success = [j for i, j in events.items() if recovery[i]["wide"] == "checked"]
        attempted = list(first.values()) if group == "first" else [
            j for j in jobs if j["kind"] == "solve" and (int(j["id"]) < 61) == (group == "catalog")]
        tables["acquired"].append(dict(key, group=group, attempts=len(attempted), paid=t["total"](attempted, "cells"),
                                       accepted=len(events), checked=len(success), wrong=len(events)-len(success),
                                       callback=sum(j["winner"] == "callback" for j in success),
                                       hof=sum(j["winner"] == "hof" for j in success),
                                       used=sum(bool(names(entries[j["learned"]]["deps"]) & x.lifted) for j in success)))
    return uses


def account(t, x, jobs, recovery, inventory, tables, settings, stream=2000):
    key = dict(run=x.stats["run"], hour=x.stats["hour"])
    mode = "branch" if settings["open_calls"] else "off"
    x.off, x.on = ("no-calls", "full") if mode == "branch" else ("full", "open-calls")
    entries = {r["name"]: r for r in t["table"](x.jobs.with_name("entries.tsv"))}
    assert entries.keys() == inventory.keys() and len(entries) == x.stats["archived"]
    assert all(r["origin"] == entries[n]["kind"] for n, r in inventory.items())
    x.opened = {n for n, r in inventory.items() if int(r["functions"])}
    x.lifted = {n for n, r in inventory.items() if r["note"] == "lifted"}
    assert x.lifted <= x.opened
    fresh = [j for j in jobs if j["callback-status"] != "nil"]
    assert all(j["kind"] == "abstract" and j["callback-status"] in {"cutoff", "complete"} for j in fresh)
    assert all(0 <= int(j["callback-work"]) <= min(25000000, int(j["cells"])) for j in jobs)
    assert settings["infer_callbacks"] or (not x.lifted and not fresh)
    for kind in ["all", *sorted({j["kind"] for j in jobs})]:
        group = jobs if kind == "all" else [j for j in jobs if j["kind"] == kind]
        tables["inside"].append(meter(t, group, "cells", "select", mode, **key, kind=kind))
    uses = retained(t, x, entries, jobs, recovery, tables, key, stream)
    active = t["expected_names"](list(entries.values()), "full")
    for n in sorted(x.opened):
        e = entries[n]
        if n in x.lifted:
            assert int(inventory[n]["support"]) >= 2 and jobs[int(e["step"])-1]["kind"] == "abstract"
        tables["functions"].append(dict(inventory[n], run=key["run"], step=e["step"], active=e["active"],
                                        general=e["general"], witness=e["witness"], accepted_callers=uses[n]))
    tables["alignment"].append(dict(key, attempts=len(fresh), complete=sum(j["callback-status"]=="complete" for j in fresh),
        work=t["total"](fresh, "callback-work"), candidates=t["total"](fresh, "callback-candidates"),
        bits=t["total"](fresh, "callback-bits"), functions=len(x.opened), active_functions=len(x.opened & active),
        lifted=len(x.lifted), remembered=sum(int(inventory[n]["sites"]) > 0 for n in x.lifted),
        active_lifted=len(x.lifted & active), callers=sum(uses[n] for n in x.lifted)))
    for arm, rows in sorted(x.arms.items()):
        demand = {"no-requirements": "off", "guarded-requirements": "guarded"}.get(arm, "select")
        action = {"open-calls": "branch", "no-calls": "off", "replay": "off", "same-trace": "same"}.get(arm, mode)
        rec = meter(t, list(rows.values()), "search", demand, action, **key, arm=arm)
        count = Counter()
        for name, r in rows.items():
            used = t["names"](r["used"])
            if used & x.opened or r["winner"] == "callback":
                tables["uses"].append(dict(key, arm=arm, task=name, winner=r["winner"], verdict=r["verdict"],
                                            lifted=",".join(sorted(used & x.lifted)), used=r["used"],
                                            program=r["program"], paid=t["paid"](r)))
            if r["verdict"] != "miss":
                for label, event in (("callback", r["winner"]=="callback"), ("higher", bool(used & x.opened)),
                                     ("lifted", bool(used & x.lifted)), ("hof", r["winner"]=="hof")):
                    count[label+"_"+r["verdict"]] += int(event)
        for typ in ("callback", "higher", "lifted", "hof"):
            for verdict in ("checked", "wrong"):
                rec[typ+"_"+verdict] = count[typ+"_"+verdict]
        tables["outside"].append(rec)


def learner(t, o, tag, seed, tables):
    run = o.kernel / "gates/results" / f"{tag}{seed}"
    keys = o.keys or P["CLOCK"] + [k for k in P["WORK"] if (run / (k + ".sexp")).exists()]
    design = A if o.admission else P
    data = inventory(t, o.kernel, run, keys)
    if o.admission:
        newest = max(keys, key=lambda k:t["SCORING"]["TRAIN"]["verify_checkpoint"](run/(k+".sexp")))
        seen = L["read"](o.kernel,run,o.output/"votes"/run.name,
                         "probe-unseen" if tag in "pb" else "general-first",newest+".sexp")
    args = dict(seed=seed, panel=24, batch=24, budget=5000000, trial=1000000, staged=False,
                transport=True, packed=True, split=True, joint=False, nominate_uses=False,
                acquisition="roots", admission="probe-unseen" if tag in "pb" else "general-first", confirm_model=False,
                sections="off", relations=False, rank_retries=False, select_inputs=True,
                open_calls=tag in "ofgpab", infer_callbacks=tag in "lfab")
    def observe(x, jobs, rows):
        account(t, x, jobs, rows, data[x.stats["hour"]], tables, args)
        x.probed = set()
        if o.admission:
            entries = {r["name"]:r for r in t["table"](x.jobs.with_name("entries.tsv"))}
            x.probed,in_vote = L["at"](seen,entries,jobs,t["expected_names"](list(entries.values()),"full"),
                                       tables,run=x.stats["run"],hour=x.stats["hour"])
            assert in_vote <= x.lifted
            for arm,answers in x.arms.items():
                uses = [t["names"](v["used"]) for v in answers.values() if v["verdict"]=="checked"]
                tables["served"].append(dict(run=run.name,hour=x.stats["hour"],arm=arm,
                       probed=sum(bool(s&x.probed) for s in uses),lifted=sum(bool(s&x.lifted) for s in uses),
                       both=sum(bool(s&x.lifted&x.probed) for s in uses)))
    return O["read_learner"](t, o, design, tag, seed, args, tables, observe)

def totals(t, rows, keys):
    return dict(paid=sum(t["paid"](rows[k]) for k in keys),
                checked=sum(rows[k]["verdict"] == "checked" for k in keys),
                wrong=sum(rows[k]["verdict"] == "wrong" for k in keys))


def compare(t, seed, series, index, tables):
    voting = "g" in series
    consequences = "d" in series
    variants = "drcb" if consequences else ("gpab" if voting else "nolf")
    base = next(iter(series[variants[0]].values()))
    tasks = sorted(base.arms["full"])
    expected = sorted(f"{s}-{i:05d}" for s in ("transfer", "shift") for i in range(128))
    assert tasks == expected
    assert all(x.inputs == base.inputs and sorted(x.arms["full"]) == tasks
               for runs in series.values() for x in runs.values())
    # Without any library there are no eligible library calls.
    ref = O["fixed"](base.arms["cold"])
    assert all(O["fixed"](x.arms["cold"]) == ref for runs in series.values() for x in runs.values())
    samples = t["clusters"](tasks, index)
    groups = {"all": tasks}
    for k in tasks:
        stream = k.split("-")[0]
        root = index[k]["root"]
        level = "nested" if index[k]["nested"] else "ordinary"
        for g in (stream, root, level, stream+"-"+root, stream+"-"+level):
            groups.setdefault(g, []).append(k)
    assert set(index[k]["root"] for k in tasks) == set(ROOTS) and len(groups["nested"]) == 64

    def pair(test, a, left, b, right, focus=True):
        d = R["compare"](t, a, left, b, right, samples)
        info = dict(seed=seed, test=test, source=d["before"], h0=d["h0"], left=left,
                    destination=d["after"], h1=d["h1"], right=right)
        src, dst = a.arms[left], b.arms[right]
        for group, ids in groups.items():
            if group != "all" and not focus:
                continue
            q = M["paired"](t, src, dst, ids, group=group, **info)
            if group == "all":
                gains = [r for k, r in dst.items() if r["verdict"] == "checked" != src[k]["verdict"]]
                lifted = sum(bool(t["names"](r["used"]) & b.lifted) for r in gains)
                attribution = {}
                if consequences:
                    attribution = dict(
                        context_gain=sum(bool(t["names"](r["used"]) & b.contexts) for r in gains),
                        contradiction_gain=sum(bool(int(r["p-conflict"])) for r in gains),
                        prefix_gain=sum(bool(int(r["p-entered"])) for r in gains))
                tables["paired"].append(dict(seed=seed, test=test, **d, **attribution, prior_checked=q["before"],
                    prior_wrong=q["prior_wrong"], prior_paid=q["prior_paid"], fixed=q["fixed"],
                    changed=q["changed"], mutual=q["mutual"], common_saved=q["common_base"]-q["common_arm"],
                    callback_gain=sum(r["winner"] == "callback" for r in gains), lifted_gain=lifted,
                    probe_gain=sum(bool(t["names"](r["used"]) & b.probed) for r in gains)))
            else:
                tables["by-group"].append(q)
        if focus:
            for k in tasks:
                if src[k]["verdict"] == dst[k]["verdict"] and src[k]["program"] == dst[k]["program"]:
                    continue
                row = dict(info, task=k, root=index[k]["root"], nested=index[k]["nested"])
                for label, case in (("from", src[k]), ("to", dst[k])):
                    for field in ("verdict", "winner", "used", "program", "search", "verification", "c-paid"):
                        row[label + "_" + field] = case[field]
                tables["changes"].append(row)

    for runs in series.values():
        for key, x in runs.items():
            focus = key in P["WORK"] or key in P["ENDPOINTS"]
            pair("deployment", x, "cold", x, "full", focus)
            pair("library", x, "cold", x, "library", focus)
            pair("guidance", x, "library", x, "full", focus)
            pair("enable", x, x.off, x, x.on, focus)
            if consequences:
                pair("require", x, x.lazy, x, x.asked, focus)
                pair("contexts", x, "no-contexts", x, "full", focus)
            if "same-trace" in x.arms:
                pair("same", x, x.off, x, "same-trace")
                pair("separate", x, "same-trace", x, x.on)
            for drop in O["G"]["ARMS"][1:]:
                pair("restore", x, drop, x, "full", False)
            if key.startswith("h") and key != "h01":
                pair("growth", runs["h01"], "full", x, "full", focus)
        lo, hi = P["WORK"]
        if lo in runs and hi in runs:
            pair("growth", runs[lo], "full", runs[hi], "full")

    for key in KEYS:
        here = {tag: runs[key] for tag, runs in series.items() if key in runs}
        focus = key in P["WORK"] or key in P["ENDPOINTS"]
        contrasts = ("gp","ab","ga","pb","gb") if voting else ("no","lf","nl","of","nf")
        if consequences:
            contrasts = ("dr", "cb", "dc", "rb", "db")
        for code in contrasts:
            if not all(c in here for c in code):
                continue
            a, b = (here[c] for c in code)
            pair(code, a, "full", b, "full", focus)
            if focus:
                pair(code+"-off", a, a.off, b, b.off)
                if consequences:
                    pair(code+"-lazy", a, a.lazy, b, b.lazy)
                    pair(code+"-asked", a, a.asked, b, b.asked)
                else:
                    pair(code+"-on", a, a.on, b, b.on)
        if len(here) != 4:
            continue
        services = ("full","off","library") if voting else ("full","off","on")
        if consequences:
            services = ("full", "lazy", "asked", "off", "no-contexts", "library")
        for service in services:
            for group, keys in groups.items():
                if not focus and group != "all":
                    continue
                measures = {tag: totals(t, x.arms[getattr(x, service, service)], keys) for tag, x in here.items()}
                for metric in ("checked", "wrong", "paid"):
                    values = {tag: measures[tag][metric] for tag in variants}
                    n,o,l,f = values.values()
                    first = "probing" if voting else "opening"
                    effect = {first:o-n,first+"_after_learning":f-l,"learning":l-n,
                              "learning_after_"+first:f-o,"interaction":f-l-o+n}
                    if consequences:
                        effect = dict(required=o-n, required_with_contexts=f-l, nomination=l-n,
                                      nomination_with_required=f-o, interaction=f-l-o+n)
                    tables["factorial"].append(dict(seed=seed,hour=key,service=service,group=group,
                                                     metric=metric,**values,both=f-n,**effect))


def main(opt):
    t = runpy.run_path(str(opt.kernel / "gates/x5-summary.py"))
    index = json.loads((t["SCORING"]["DATA"] / "index.json").read_text())
    tables = defaultdict(list)
    design = A if opt.admission else P
    for seed in design["SEEDS"]:
        data = {tag: learner(t, opt, tag, seed, tables) for tag in design["VARIANTS"]}
        compare(t, seed, data, index, tables)
    opt.output.mkdir(parents=True,exist_ok=True)
    for name, rows in tables.items():
        if rows:
            X["save"](opt.output / (name + ".tsv"), rows)


if __name__ == "__main__":
    p = ArgumentParser(description=__doc__)
    p.add_argument("kernel", type=Path, help="Restored v2 directory including the run folders")
    p.add_argument("output", type=Path)
    p.add_argument("--evidence", type=Path, required=True, help="Interruption receipts, if any")
    p.add_argument("--keys", nargs="+", choices=KEYS, help="Only these releases, skip final process checks")
    p.add_argument("--admission", action="store_true", help="Use the probedCalls design and verify all votes")
    opt = p.parse_args()
    if opt.keys and any(k.startswith("h") for k in opt.keys) and "h01" not in opt.keys:
        p.error("Include h01 as the reference dictionary")
    main(opt)
