"""Validate and cross the training and serving decisions on the matched streams.

An optional second training pass measures use inside the workshop. The
first pass owns the state and the score. No times from a second run are
substituted. All summaries are derived from receipts, never training data.
"""
from argparse import ArgumentParser
from collections import defaultdict
import json
from pathlib import Path
import runpy
from types import SimpleNamespace

HERE = Path(__file__).resolve().parent
RR = runpy.run_path(str(HERE / "recurrence-report.py"))
canonical = runpy.run_path(str(HERE / "check_resume.py"))["canonicalized"]
save = RR["X5"]["save"]
CONTROLS = ("no-policy", "no-guards", "no-theory", "no-words")
COUNTERS = ("observation-cells", "sites", "replays")
PHASES = ("pass1", "state")
SEEDS = (10193, 12409)
STREAMS = ("directA", "directB", "indirectA", "indirectB")


def inspect(t, run, seed, enabled):
    raw = (run / "manifest.json").read_text()
    opts = json.loads(raw)["settings"]
    actual, key = t["SCORING"]["TRAIN"]["fingerprint"](SimpleNamespace(sbcl="sbcl", **opts))
    assert raw == actual
    assert opts == dict(acquisition="roots", admission="witness-first", batch=24,
                        budget=5_000_000, confirm_model=False, joint=False, nominate_uses=False,
                        packed=True, panel=24, relations=enabled, sections="off", seed=seed,
                        split=True, staged=True, transport=False, trial=1_000_000)
    proc = json.loads((run / "process.jsonl").read_text())
    assert not any(proc[x] for x in ("steps", "seconds", "resume", "status"))
    other = "no-relations" if enabled else "relations"
    results = []
    for phase in PHASES:
        extras = [other]
        if phase == "state":
            extras.extend(CONTROLS)
        x = RR["verify_score"](t, run, phase, key, extras)
        x.proc = proc
        for name, rows in x.arms.items():
            on = (name != other if enabled else name == other) and name != "cold"
            for r in rows.values():
                assert 0 <= int(r[COUNTERS[0]]) <= int(r["search"])
                assert on or not any(int(r[k]) for k in COUNTERS)
                assert on or r["winner"] != "observation"
                assert r["verdict"] in ("checked", "wrong", "miss")
                assert (r["verdict"] == "miss") == (r["status"] != "solved")
        results.append(x)
    a, b = results
    assert RR["stable"](a.jobs) == RR["stable"](b.jobs[:len(a.jobs)])
    assert all(r["kind"] != "solve" or int(r["id"]) < 61 for r in a.jobs)
    assert sum(r["kind"] == "solve" and int(r["id"]) >= 61 for r in b.jobs) == 96
    assert {int(r["id"]) for r in b.jobs if r["kind"] == "solve"} == set(range(157))
    assert len(b.jobs) == len(canonical(run / "events.sexp"))
    return results


def reference(o, stream, seed, t, run, results):
    prior = Path(o.previous + "-" + stream) / "v2/gates/results" / ("same2" + str(seed))
    assert canonical(prior / "events.sexp") == canonical(run / "events.sexp")
    for phase, x in zip(PHASES, results):
        folder = prior / "score" / phase
        def original(name):
            return t["table"](folder / (name + ".tsv"))
        assert RR["stable"](x.jobs) == RR["stable"](original("info/jobs"))
        assert x.items == original("info/entries")
        assert x.recovery == original("info/recovery")
        n = 0
        for d in sorted(folder.iterdir()):
            if not (d / "tasks.tsv").is_file():
                continue
            new = x.arms[d.name]
            old = original(d.name + "/tasks")
            assert len(new) == len(old) == 480
            assert all(set(new[r["task"]]) == set(r) | set(COUNTERS) for r in old)
            actual = [{k:new[r["task"]][k] for k in r} for r in old]
            assert RR["stable"](actual) == RR["stable"](old), (stream, seed, phase, d.name)
            n += 1
        assert n == 2 + (len(x.active) if phase == "state" else 1)
        yield dict(stream=stream, seed=seed, checkpoint=phase, jobs=len(x.jobs),
                   entries=len(x.items), arms=n, cases=n*480)


def metered(t, meters, run, stream, seed, results):
    base = meters / f"{stream}-{seed}"
    assert canonical(base.with_suffix(".sexp")) == canonical(run / "events.sexp")
    assert not base.with_suffix(".err").read_bytes()
    samples = base.with_suffix(".txt").read_text().splitlines()
    for row, source in zip(results[1].jobs, samples, strict=True):
        step, kind, work, observed, sites, replays = source.split()
        assert (row["step"], row["kind"], row["cells"]) == (step, kind, work)
        assert 0 <= int(observed) <= int(work), (step, kind, work, observed)
        yield dict(stream=stream, seed=seed, step=step, phase=PHASES[int(int(step)>len(results[0].jobs))],
                   kind=kind, work=work, observed=observed, sites=sites, replays=replays,
                   winner=row["winner"], learned=row["learned"])


def training(t, x, prior, info):
    stream = [r for r in x.recovery if r["task"].startswith("stream-")]
    catalog = [r for r in x.recovery if not r["task"].startswith("stream-")]
    assert len(catalog) == 61
    # At pass one recovery may also list the as yet unseen stream as misses.
    assert len(stream) in (0, 96) and (prior is None or len(stream) == 96)
    out = dict(info, jobs=len(x.jobs), definitions=len(x.items), active=len(x.active),
               total=int(x.last["total"]), added=len(x.active-prior.active) if prior else len(x.active),
               removed=len(prior.active-x.active) if prior else 0,
               extra=int(x.last["total"]) - (int(prior.last["total"]) if prior else 0))
    if prior:
        out.update(process_s=x.proc["elapsed"], cpu=x.proc["cpu"], peak_kib=x.proc["peak_kib"])
    for col in ("solve", "validation", "oracle", "verify", "record", "vocabulary", "price-hit", "price-miss"):
        out[col] = t["total"](x.jobs, col)
    out["observation_wins"] = sum(j["winner"] == "observation" for j in x.jobs)
    for name, rows in (("catalog", catalog), ("stream", stream)):
        names = {r["entry"] for r in rows if r["entry"] != "nil"}
        out[name + "_found"] = sum(r["entry"] != "nil" for r in rows)
        out[name + "_wide"] = sum(r["wide"] == "checked" for r in rows)
        out[name + "_wrong"] = sum(r["wide"] == "wrong" for r in rows)
        out[name + "_active"] = len(names & x.active)
    return out


def totals(t, rows, setup, **info):
    all_rows = list(rows.values())
    hits = [r for r in all_rows if r["winner"] == "observation"]
    observed = [r for r in all_rows if int(r["observation-cells"])]
    result = dict(info, n=len(rows), checked=sum(r["verdict"]=="checked" for r in all_rows),
                  wrong=sum(r["verdict"]=="wrong" for r in all_rows), paid=sum(map(t["paid"], all_rows)),
                  observed=len(observed), hits=sum(r["verdict"]=="checked" for r in hits),
                  false_hits=sum(r["verdict"]=="wrong" for r in hits), setup=setup["restore-cells"],
                  vocab=setup["vocab-cells"],
                  cpu_s=round(sum(t["real"](r["cpu"]) for r in all_rows), 6),
                  wall_s=round(sum(t["real"](r["seconds"]) for r in all_rows), 6),
                  allocated=t["total"](all_rows, "allocated"),
                  no_site=sum(int(r["sites"]) == 0 for r in observed),
                  no_site_cost=sum(int(r["observation-cells"]) for r in observed if int(r["sites"]) == 0))
    for col in COUNTERS + ("search", "verification", "judge", "wake-banks", "witness", "witness-cells"):
        result[col] = t["total"](all_rows, col)
    return result


def paired(t, base, treatment, ids, **info):
    scores = RR["score"](t, base, treatment, ids)
    assert not (info.keys() & scores.keys())
    r = dict(info, **scores)
    r["fixed"] = sum(base[k]["verdict"]=="wrong" != treatment[k]["verdict"] for k in ids)
    r["changed"] = sum(base[k]["program"] != treatment[k]["program"] for k in ids)
    r["new_observation"] = sum(base[k]["verdict"] != "checked" == treatment[k]["verdict"]
                               and treatment[k]["winner"] == "observation" for k in ids)
    return r


def access_cases(path):
    # These records omit nondeterministic machine timings. They are
    # only used as the baseline of a paired comparison.
    read = runpy.run_path(str(HERE / "service-report.py"))["read"]
    cases = defaultdict(dict)
    for r in read(path / "cases.tsv.xz"):
        if r["mode"] == "shared":
            label = r["stream"], int(r["seed"]), r["arm"], r["checkpoint"]
            assert r["task"] not in cases[label]
            cases[label][r["task"]] = r
    assert len(cases) == 20 and all(len(rows) == 480 for rows in cases.values())
    return cases


def cross(t, records, index, seed, stream, phase, a, b, c=None, access=None):
    matches = (("deploy", a, "full", a, "relations"),
               ("withdrawal-reversed", b, "no-relations", b, "full"),
               ("combined", a, "full", b, "full"),
               ("train", a, "relations", b, "full"),
               ("retained", a, "full", b, "no-relations"))
    if c:
        for prior, arm, original in ((a, "basic", "relations"), (b, "rel", "full")):
            side = "directA" if phase == "pass1" else stream
            prior.arms["shared"] = access[side, seed, arm, phase]
            prior.setup["shared"] = prior.setup[original]
            assert set(prior.arms["shared"]) == set(c.arms["full"])
        matches += (("all-shared", a, "full", c, "full"),
                    ("from-rel", b, "full", c, "full"),
                    ("train-shared", a, "shared", c, "full"),
                    ("reprice-shared", b, "shared", c, "full"),
                    ("retained-shared", a, "full", c, "no-relations"),
                    ("use-shared", c, "no-relations", c, "full"))
    info = dict(stream=stream, seed=seed, checkpoint=phase)
    ids = sorted(a.arms["full"])
    assert all(ids == sorted(x.arms["full"]) for x in (a, b))
    panels = {"all": ids,
              "same": [k for k in ids if index[k]["family"] == stream[-1]],
              "other": [k for k in ids if index[k]["family"] != stream[-1]],
              "shift": [k for k in ids if k.startswith("shift-")],
              "transfer": [k for k in ids if k.startswith("transfer-")]}
    assert all(len(c)==240 for c in list(panels.values())[1:])
    for label, old, old_arm, new, new_arm in matches:
        x, y = old.arms[old_arm], new.arms[new_arm]
        for group, selected in panels.items():
            r = paired(t, x, y, selected, **info, view=label, sample=group)
            r["training_delta"] = int(new.last["total"]) - int(old.last["total"])
            r["restore_delta"] = int(new.setup[new_arm]["restore-cells"]) - int(old.setup[old_arm]["restore-cells"])
            if group == "all":
                # Restoration includes the rebuilt vocabulary. The
                # separate vocabulary column is a subset of this bill.
                assert all(int(c.setup[m]["restore-cells"]) >= int(c.setup[m]["vocab-cells"])
                           for c, m in ((new, new_arm), (old, old_arm)))
                r["one_workload_net"] = r["net_saved"] - r["training_delta"] - r["restore_delta"]
            records["paired"].append(r)
        for k in ids:
            if any(x[k][f]!=y[k][f] for f in ("program", "verdict", "winner")):
                records["changes"].append(dict(**info, view=label, task=k, family=index[k]["family"],
                    before=x[k]["verdict"], after=y[k]["verdict"], route_before=x[k]["winner"],
                    route_after=y[k]["winner"], old=x[k]["program"], new=y[k]["program"]))


def report(o):
    o.out.mkdir(exist_ok=True, parents=True)
    if o.pack:
        o.pack.mkdir(exist_ok=True, parents=True)
    records, reference_pass, common_data = defaultdict(list), {}, {}
    access = access_cases(o.access) if o.shared else None
    for stream in STREAMS:
        kernel = Path(o.prefix + "-" + stream) / "v2"
        root = kernel / "gates/results"
        t = runpy.run_path(str(kernel / "gates/x5-summary.py"))
        index = json.loads((root / "tasks/x5/index.json").read_text())
        selected = {k:r for k,r in index.items() if not k.startswith("stream-")}
        assert not common_data or common_data == selected
        common_data = selected
        for seed in SEEDS:
            by_arm = {}
            methods = ("basic", "rel", "shared") if o.shared else ("basic", "rel")
            for arm in methods:
                current = Path(o.shared + "-" + stream) / "v2" if arm == "shared" else kernel
                t = runpy.run_path(str(current / "gates/x5-summary.py"))
                target = current / "gates/results"
                if arm == "shared":
                    assert (target/"tasks/x5/SHA256SUMS").read_bytes() == (root/"tasks/x5/SHA256SUMS").read_bytes()
                run = target / (("basic" if arm == "basic" else "rel") + str(seed))
                label = f"{stream}-{arm}{seed}"
                data = inspect(t, run, seed, arm != "basic")
                by_arm[arm] = data
                if arm == "basic":
                    records["control"].extend(reference(o, stream, seed, t, run, data))
                elif arm == "rel" and o.meters:
                    records["meter"].extend(metered(t, o.meters, run, stream, seed, data))
                first, last = data
                prev = reference_pass.setdefault((seed, arm), first)
                assert RR["stable"](first.jobs) == RR["stable"](prev.jobs)
                assert first.items == prev.items
                for name, rows in first.arms.items():
                    assert RR["stable"](rows.values()) == RR["stable"](prev.arms[name].values())
                for phase, x in zip(PHASES, data):
                    info = dict(stream=stream, seed=seed, checkpoint=phase, arm=arm)
                    records["learning"].append(training(t, x, first if phase=="state" else None, info))
                    for mode, rows in sorted(x.arms.items()):
                        if mode.startswith("omit-"):
                            continue
                        records["scores"].append(totals(t, rows, x.setup[mode], **info, mode=mode))
                        if mode in ("cold", "library", *CONTROLS):
                            records["guidance"].append(paired(t, rows, x.arms["full"], sorted(rows),
                                                              **info, source=mode))
                last.stats = dict(run=label, hour="state")
                for r in RR["RET"]["relevance"](t, last):
                    r["new"] = int(r["name"] not in first.active)
                    r["stream"] = int(any(y["entry"] == r["name"] and y["task"].startswith("stream-")
                                          for y in last.recovery))
                    records["omissions"].append(r)
                for row in RR["DO"]["decisions"](run, last.here / "info"):
                    records["campaigns"].append(dict(case=label, **row))
                if o.pack:
                    RR["X5"]["pack"](run, o.pack / (label + ".tar.xz"), PHASES)
                print("Verified", label, flush=True)
            for i, phase in enumerate(PHASES):
                cross(t, records, index, seed, stream, phase, by_arm["basic"][i], by_arm["rel"][i],
                      by_arm["shared"][i] if o.shared else None, access)
    for name, rows in records.items():
        save(o.out / (name + ".tsv"), rows)


if __name__ == "__main__":
    cli = ArgumentParser(description=__doc__)
    cli.add_argument("prefix", help="path prefix before -directA, -directB, -indirectA, -indirectB")
    cli.add_argument("previous", help="path prefix of the same2 confirmation")
    cli.add_argument("out", type=Path)
    cli.add_argument("--pack", type=Path)
    cli.add_argument("--meters", type=Path)
    cli.add_argument("--shared", help="path prefix of the shared training builds")
    cli.add_argument("--access", type=Path, help="verified tables from stage-access.py")
    opts = cli.parse_args()
    if bool(opts.shared) != bool(opts.access):
        cli.error("Use --access together with --shared")
    report(opts)
