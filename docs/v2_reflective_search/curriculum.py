"""Reproduce §4.6 on a restored graded tree or verify an archived run.

Use 'pass1' or 'state' on that checkpoint, 'report' on a run with both.
The last stage has no feedback to the agenda. The scoring workers each
start a new VM. Only worker scripts load third-pass rows.
"""

import argparse
from collections import Counter
import json
from pathlib import Path
import runpy
import subprocess
import sys
from types import SimpleNamespace

REPORT = runpy.run_path(str(Path(__file__).with_name("x5-reports.py")))
BASE = ("cold", "library", "wake", "full")
ARMS = {"pass1": BASE, "state": BASE + ("no-guards", "no-theory", "no-policy", "no-words")}


def stage_controls(variant):
    if not variant:
        return ARMS
    swap = "no-calls" if variant == "f" else "open-calls"
    return dict(pass1=BASE, state=ARMS["state"] + (swap,"no-requirements","relations"))


def integrated_settings(seed, variant):
    return dict(seed=seed,staged=True,transport=True,packed=True,split=True,
                panel=24,batch=24,budget=5000000,trial=1000000,sections="off",
                admission="general-first",acquisition="roots",select_inputs=True,
                joint=False,nominate_uses=False,rank_retries=False,relations=False,
                confirm_model=False,open_calls=variant=="f",infer_callbacks=variant=="f")


def price(args, run, kernel):
    cmd = [sys.executable, "-I", "gates/x5-score.py", run, "--checkpoint", args.action,
           "--jobs", str(args.jobs), "--arms", *stage_controls(args.integrated)[args.action], "--skip-ablations"]
    if args.resume:
        cmd.append("--resume")
    subprocess.run(cmd, check=True, cwd=kernel)


def compare(base, full, keys, pair, paid):
    shared = [k for k in keys if full[k]["verdict"] == base[k]["verdict"] == "checked"]
    v = pair(base, full, keys)
    old = Counter(base[k]["verdict"] for k in keys)
    common_paid = sum(paid(full[k]) for k in shared)
    ratio = sum(paid(base[k]) for k in shared) / common_paid if common_paid else None
    passes = bool(shared and v["common_arm"] and 5 * v["checked"] >= 6 * old["checked"]
                  and v["wrong"] <= old["wrong"] and 2 * v["common_base"] >= 3 * v["common_arm"])
    return dict(prior=old["checked"], prior_wrong=old["wrong"],
                ratio_checked=round(ratio, 6) if ratio else "", passes=int(passes), **v)


def exposure(jobs, first):
    training = [int(r["id"]) for r in jobs if r["kind"] == "solve"]
    catalog = Counter(i for i in training if i < 61)
    assert set(catalog) == set(range(61)) and max(catalog.values()) <= 2
    stream = [i for i in training if i >= 61]
    assert sorted(stream) == ([] if first else list(range(61, 445)))
    return len(catalog), len(stream)


def analyze(run, kernel, out, integrated=None):
    tools = runpy.run_path(str(kernel / "gates/x5-summary.py"))
    sc = tools["SCORING"]
    raw = (run / "manifest.json").read_text()
    params = json.loads(raw)["settings"]
    fresh, code = sc["TRAIN"]["fingerprint"](SimpleNamespace(sbcl="sbcl", **params))
    assert raw == fresh
    if integrated:
        assert params==integrated_settings(params["seed"],integrated)
        assert run.name==integrated+str(params["seed"])
        events=[json.loads(r) for r in (run/"process.jsonl").read_text().splitlines()]
        assert len(events)==1 and events[0]["status"]==0 and not events[0]["resume"]
    else:
        assert params["staged"] and not (params["transport"] or params["nominate_uses"])
        assert params["joint"] == params["packed"] and params["seed"] in {1877, 6217}
    assert (params["budget"], params["trial"], params["panel"], params["batch"]) == (5000000, 1000000, 24, 24)
    index = json.loads((sc["DATA"] / "index.json").read_text())
    out.mkdir(parents=True)
    training, all_runs, costs, arms = [], {}, {}, []
    live = {}
    for checkpoint, expected in stage_controls(integrated).items():
        first = checkpoint == "pass1"
        path, _, spec = REPORT["check_score"](run, checkpoint, code, tools)
        assert set(spec["arms"]) == set(expected) and not spec["ablations"]
        manifest, entries, results, setup = tools["load_score"](path)
        assert manifest == spec
        jobs = tools["table"](path / "info/jobs.tsv")
        if first:
            prefix, sample, gold = jobs, spec["inputs"], results["cold"]
        else:
            assert prefix == jobs[:len(prefix)] and sample == spec["inputs"]
            assert all(row[k] == gold[key][k] for key, row in results["cold"].items()
                       for k in ("status", "program", "search", "verification", "verdict"))
        catalog, stream = exposure(jobs, first)
        rows = [r for r in jobs if r["kind"] == "solve"]
        assert all(int(r["budget"]) == 5000000 for r in rows)
        assert all(index[k]["depth"] in (5, 6) for k in gold)
        last = jobs[-1]
        assert int(last["total"]) == tools["total"](jobs, "cells")
        assert int(last["active"]) == tools["total"](entries, "active")
        training.append(dict(checkpoint=checkpoint, catalog=catalog, stream=stream,
                             attempts=len(rows), roots=int(last["solved"]), job=len(jobs),
                             definitions=len(entries), deployed=int(last["active"]),
                             guarded=sum(r["guard"] != "nil" and int(r["active"]) for r in entries),
                             **{kind: sum(r["kind"] == kind and r["keep"] == "t" for r in jobs)
                                for kind in ("guards", "vocabulary", "policy", "inverse", "equations", "orientation")},
                             cost=int(last["total"]), wall=tools["real"](last["wall"])))
        for key, result in results.items():
            label = ("first-" if first else "second-") + key
            config = setup[key]
            restore = int(config["restore-cells"])
            vocab = int(config["vocab-cells"]) if key == "wake" else 0
            cost = (0 if key == "cold" else int(last["total"])) + restore + vocab
            v = tools["pair"](gold, result, sorted(gold))
            if integrated:
                assert all(int(r["c-unverified"])==int(r["d-unverified"])==0 for r in result.values())
                if key=="wake":
                    live[label]=bool(vocab and v["wake_banks"])
            elif key == "wake":
                assert vocab and v["wake_banks"], "Inert passive comparator"
            if key in ("cold", "library", "no-words"):
                assert v["wake_banks"] == 0
            arms.append(dict(arm=label, restore=restore, build=vocab, startup=cost, net=v["net_saved"]-cost, **v))
            all_runs[label], costs[label] = result, cost
    REPORT["save"](out / "training.tsv", training)
    REPORT["save"](out / "arms.tsv", arms)
    comparisons = []
    full = all_runs["second-full"]
    for label, base in all_runs.items():
        for name, keys in tools["task_groups"](sorted(gold), index).items():
            v = compare(base, full, keys, tools["pair"], tools["paid"])
            if integrated:
                v["live"]=int(live.get(label,True))
                if not v["live"]:
                    v["passes"]=0
            comparisons.append(dict(before=label, group=name, **v,
                                    net=v["net_saved"] + costs[label] - costs["second-full"]))
    REPORT["save"](out / "comparisons.tsv", comparisons)
    required = [v for v in comparisons if v["group"] == "all" and
                v["before"] in ("first-wake", "second-library")]
    for v in required:
        print(run.name, v["before"], v["prior"], v["prior_wrong"], "to", v["checked"], v["wrong"],
              v["common_ratio"], "search,", v["ratio_checked"], "including checks,", v["net"], "net once")
    assert len(required) == 2
    print("§4.6", "met" if all(r["passes"] for r in required) else "missed")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=(*ARMS, "report"))
    parser.add_argument("run", type=Path)
    parser.add_argument("--kernel", type=Path, default=Path("v2"))
    parser.add_argument("--jobs", type=int, default=4)
    parser.add_argument("--integrated",choices=["n","f"],help="Match the corresponding integrated learner")
    parser.add_argument("--resume", action="store_true")
    parser.add_argument("--out", type=Path)
    parser.add_argument("--pack", type=Path)
    opt = parser.parse_args()
    path, src = opt.run.resolve(), opt.kernel.resolve()
    if opt.action in ARMS:
        price(opt, path, src)
    else:
        analyze(path, src, opt.out or path / "report", opt.integrated)
        if opt.pack:
            REPORT["pack"](path, opt.pack, ARMS)
