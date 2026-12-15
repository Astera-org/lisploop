"""Paid observations and general expressions in X5.

Use the matched journal, charge, recovery, and scope checks of the two
earlier factorials. Attribute nomination, voting, admission, use and
service on/off effects independently. All probe receipts are checked
through the latest selected checkpoint.
"""
from argparse import ArgumentParser
from collections import Counter, defaultdict
import json
from pathlib import Path
import runpy

HERE = Path(__file__).resolve().parent
I = runpy.run_path(str(HERE / "integrated-report.py"))
P = runpy.run_path(str(HERE / "consequence.py"))
O, L, X = (I[k] for k in ("O", "L", "X"))
OUTCOMES = "complete conflict limited definition depth fault fuel scope".split()
FIELDS = [*OUTCOMES, "answers", "entered", "paid"]


def proofs(rows, mode, **meta):
    count = Counter()
    for r in rows:
        v = {key: int(r["p-" + key]) for key in FIELDS}
        assert all(value >= 0 for value in v.values())
        assert 0 <= v["paid"] <= int(r["c-paid"])
        assert v["entered"] <= v["answers"]
        if mode == "off":
            assert not any(v.values())
        else:
            assert mode in ("first","dependent") and v["entered"] <= v["complete"]
        assert sum(v[name] for name in OUTCOMES) <= int(r["c-opened"])
        count.update(v)
    return dict(meta, mode=mode, cases=len(rows), touched=sum(int(r["p-paid"])>0 for r in rows),
                contradicted=sum(int(r["p-conflict"])>0 for r in rows),
                split=sum(int(r["p-entered"])>0 for r in rows),
                **{k:count[k] for k in FIELDS})


def nominations(t, x, jobs, recovery, entries, observations, settings, tables, key):
    seq = list(entries.values())
    active = t["expected_names"](seq, "full")
    contexts = {n for n, v in entries.items() if v["kind"] == "context"}
    assert contexts <= x.opened and not x.lifted & contexts
    x.contexts = contexts
    removed = active - t["expected_names"](seq, "no-contexts")
    assert removed & contexts == active & contexts
    permitted = settings["nominate_contexts"]
    new = {}
    attempts = Counter()
    for j in jobs:
        n = j["context-name"]
        if n == "nil":
            assert j["context-index"] == "-" and all(int(j["context-" + k]) == 0
                                                    for k in ("choices", "new", "bits"))
            continue
        assert j["kind"] == "lift" and permitted
        assert 0 < int(j["context-choices"]) <= int(j["general"]) <= 4
        assert 0 <= int(j["context-index"]) < int(j["general"])
        assert int(j["context-bits"]) > 0 and n in entries
        attempts[n] += 1
        created = entries[n]["step"] == j["step"]
        assert created == bool(int(j["context-new"]))
        if created:
            assert n not in new and n in contexts
            new[n] = j
    assert new.keys() == contexts
    assert permitted or not (contexts or attempts)
    x.probed, in_vote = L["at"](observations, entries, jobs, active, tables, **key)
    assert in_vote <= x.lifted
    paths = [row for row in tables["path"] if row["name"] in contexts and
             all(row[k] == v for k,v in key.items())]
    callers = Counter()
    for j in jobs:
        if j["kind"] == "solve" and j["learned"] != "nil":
            r = recovery[int(j["id"])]
            assert r["entry"] == j["learned"]
            if r["wide"] == "checked":
                callers.update(contexts & t["names"](entries[r["entry"]]["deps"]))
    for name, row in sorted(new.items()):
        events = [r for r in paths if r["name"] == name]
        entry = entries[name]
        tables["contexts"].append(dict(
            key, name=name, step=row["step"], bits=row["context-bits"],
            choice=row["context-index"], alternatives=row["context-choices"], proposals=attempts[name],
            campaigns=len(events), eligible=sum(int(e["eligible"]) for e in events),
            grouped=sum(int(e["groups"]) > 0 for e in events),
            trials=sum(bool(e["step"]) for e in events), trial_work=sum(e["vote_work"] for e in events),
            approved=sum(int(e["approved"]) for e in events), admitted=sum(int(e["admitted"]) for e in events),
            active=entry["active"], general=entry["general"], witness=entry["witness"],
            used_training=callers[name], deps=entry["deps"], program=entry["program"]))
    tables["nominations"].append(dict(
        key, enabled=int(permitted), experiments=sum(j["kind"]=="lift" for j in jobs),
        pairs=t["total"](jobs, "general"), specialized=t["total"](jobs, "specialized"),
        candidates=t["total"](jobs, "context-choices"), named=sum(attempts.values()),
        repeated=sum(attempts.values())-len(new), new=len(new), retained=len(active & contexts),
        removed_with_callers=len(removed), checked_training_uses=sum(callers.values()),
        seen_in_campaign=len({row["name"] for row in paths}),
        tried=len({row["name"] for row in paths if row["step"]}),
        approved=len({row["name"] for row in paths if row["approved"]}),
        ever_admitted=len({row["name"] for row in paths if row["admitted"]})))
    full = x.arms["full"]
    if not removed:
        assert O["fixed"](full) == O["fixed"](x.arms["no-contexts"])
    return removed


def service(t, x, jobs, removed, enabled, tables, key):
    mode = "first" if enabled else "off"
    x.lazy, x.asked = ("required-off", "full") if enabled else ("full", "required-first")
    assert x.lazy in x.arms and x.asked in x.arms
    for kind in ["all", *sorted({j["kind"] for j in jobs})]:
        subset = jobs if kind == "all" else [j for j in jobs if j["kind"] == kind]
        tables["training-proof"].append(proofs(subset, mode, kind=kind, **key))
    for arm, rows in sorted(x.arms.items()):
        behavior = {"no-calls":"off", "replay":"off", "required-first":"first",
                    "required-off":"off"}.get(arm,mode)
        purchase = proofs(rows.values(), behavior, arm=arm, **key)
        for status in ("checked", "wrong"):
            used = [t["names"](v["used"]) for v in rows.values() if v["verdict"]==status]
            for k, permitted in (("context", x.contexts), ("dependent", removed),
                                 ("lifted", x.lifted), ("trial", x.probed)):
                purchase[status+"_"+k] = sum(bool(u & permitted) for u in used)
        if arm == "no-contexts":
            assert not (purchase["checked_dependent"] or purchase["wrong_dependent"])
        tables["service-proof"].append(purchase)
    for task, case in x.arms[x.asked].items():
        old = x.arms[x.lazy][task]
        assert int(old["p-paid"]) == 0
        if not any(int(case["p-"+k]) for k in FIELDS):
            assert O["fixed"]({task:case}) == O["fixed"]({task:old})


def learner(t, opt, tag, seed, tables):
    run = opt.kernel / "gates/results" / f"{tag}{seed}"
    keys = opt.keys or P["CLOCK"]+[k for k in P["WORK"] if (run/(k+".sexp")).exists()]
    inventory = I["inventory"](t, opt.kernel, run, keys)
    top = max(keys, key=lambda k:t["SCORING"]["TRAIN"]["verify_checkpoint"](run/(k+".sexp")))
    observations = L["read"](opt.kernel, run, opt.output / "votes" / run.name, "probe-unseen", top+".sexp")
    config = dict(seed=seed, panel=24, batch=24, budget=5000000, trial=1000000, staged=False,
                  transport=True, packed=True, split=True, joint=False, nominate_uses=False,
                  acquisition="roots", admission="probe-unseen", confirm_model=False,
                  sections="off", relations=False, rank_retries=False, select_inputs=True,
                  open_calls=True, infer_callbacks=True, required_answers="first" if tag in "rb" else "off",
                  nominate_contexts=tag in "cb")

    def observe(x, jobs, rows):
        key = dict(run=run.name,hour=x.stats["hour"])
        I["account"](t, x, jobs, rows, inventory[key["hour"]], tables, config)
        entries = {r["name"]:r for r in t["table"](x.jobs.with_name("entries.tsv"))}
        removed = nominations(t, x, jobs, rows, entries, observations, config, tables, key)
        service(t, x, jobs, removed, config["required_answers"]=="first", tables, key)

    return O["read_learner"](t, opt, P, tag, seed, config, tables, observe)


def main(opt):
    t = runpy.run_path(str(opt.kernel / "gates/x5-summary.py"))
    index = json.loads((t["SCORING"]["DATA"] / "index.json").read_text())
    tables = defaultdict(list)
    for seed in P["SEEDS"]:
        data = {tag:learner(t,opt,tag,seed,tables) for tag in P["VARIANTS"]}
        I["compare"](t, seed, data, index, tables)
    for name, records in tables.items():
        if records:
            X["save"](opt.output / (name+".tsv"), records)


if __name__ == "__main__":
    p = ArgumentParser(description=__doc__)
    p.add_argument("kernel", type=Path)
    p.add_argument("output", type=Path)
    p.add_argument("--evidence", type=Path, required=True)
    p.add_argument("--keys", nargs="+", choices=P["CLOCK"]+P["WORK"])
    o = p.parse_args()
    if o.keys and any(k.startswith("h") for k in o.keys) and "h01" not in o.keys:
        p.error("Include h01 to measure the change since the first release")
    main(o)

