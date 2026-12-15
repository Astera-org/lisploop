"""Pair every frozen X5 arm with its control, and optionally with an earlier hour.

Run after x5-score.py. This reads only the scoring directory and, for
real runs, the hash-checked expression index. Scoring and the agenda
never load this program. NumPy is used only for bootstrap resampling.
"""

import argparse
from collections import Counter, defaultdict
import csv
import json
import math
from pathlib import Path
import runpy

import numpy as np

SCORING = runpy.run_path(str(Path(__file__).with_name("x5-score.py")))
DRAWS = 10000
SEED = 20261213


def table(file):
    with file.open(newline="") as f:
        return list(csv.DictReader(f, delimiter="\t"))


def save(folder, name, rows):
    if not rows:
        return
    with (folder / f"{name}.tsv").open("w", newline="") as f:
        names = dict.fromkeys(k for row in rows for k in row)
        w = csv.DictWriter(f, fieldnames=list(names), delimiter="\t", lineterminator="\n", restval=0)
        w.writeheader()
        w.writerows(rows)


def real(x):
    return float(x.lower().replace("d", "e"))


def names(x):
    return set(filter(None, x.split(",")))


def total(rows, column):
    return sum(int(r[column]) for r in rows)


def paid(row):
    return int(row["search"]) + int(row["verification"])


def by(rows, field):
    groups = defaultdict(list)
    for r in rows:
        groups[r[field]].append(r)
    return groups


def birth_report(out, jobs, entries):
    """Definitions and discoveries are different. Multiple tasks can share one name."""
    hourly, kinds, acquisition = [], [], []
    for hour, block in by(jobs, "hour").items():
        new = [e for e in entries if e["hour"] == hour]
        last = block[-1]
        hourly.append(dict(hour=hour, end_step=last["step"], wall=real(last["wall"]),
                           cpu=round(sum(real(r["cpu"]) for r in block), 6),
                           jobs=len(block), cells=total(block, "cells"), cumulative=last["total"],
                           allocated=total(block, "allocated"), peak_dynamic=max(int(r["dynamic"]) for r in block),
                           new_roots=sum(r["kind"] == "solve" and r["learned"] != "nil" for r in block),
                           cumulative_roots=last["solved"], active=last["active"], definitions=len(new),
                           cumulative_definitions=last["definitions"],
                           **Counter("new_" + e["kind"] for e in new)))
        for kind, group in by(block, "kind").items():
            values = {k: total(group, k) for k in
                      "solve verify validation oracle record vocabulary rounds added conflicts witness "
                      "splits witness-cells admitted retired skipped defined inverses equations general "
                      "specialized orientations guards templates words links traversals calls "
                      "nomination deferred".split() if k in group[0]}
            kinds.append(dict(hour=hour, kind=kind, jobs=len(group), cells=total(group, "cells"),
                              seconds=round(sum(real(r["seconds"]) for r in group), 6),
                              kept=sum(r["keep"] == "t" for r in group), **values))
        for regime, group in by([r for r in block if r["kind"] == "solve"], "regime").items():
            acquisition.append(dict(hour=hour, regime=regime, attempts=len(group),
                                    distinct=len(by(group, "id")), work=total(group, "cells"),
                                    learned=sum(r["learned"] != "nil" for r in group),
                                    refutations=total(group, "added"), oracle=total(group, "oracle"),
                                    **Counter("status_" + r["status"] for r in group)))
    if (int(jobs[-1]["total"]) != total(jobs, "cells")
            or int(jobs[-1]["definitions"]) != len(entries)
            or int(jobs[-1]["active"]) != total(entries, "active")
            or int(jobs[-1]["solved"]) != total(hourly, "new_roots")):
        raise ValueError("Inconsistent agenda counts")
    save(out, "hours", hourly)
    save(out, "jobs-by-kind", kinds)
    save(out, "acquisition", acquisition)


def recovery_report(out, rows, steps, index):
    if len(rows) != 61 + sum(k.startswith("stream-") for k in index):
        raise ValueError("Unexpected number of retention tasks")
    catalog, stream = rows[:61], rows[61:]
    pinned = [r for r in catalog if int(r["pinned"])]
    if len(pinned) != 51 or any(int(r["pinned"]) for r in stream):
        raise ValueError("Inconsistent recovery checklist")
    attempts = {r["id"] for r in steps if r["kind"] == "solve"}
    if sum(r["entry"] != "nil" for r in rows) != int(steps[-1]["solved"]):
        raise ValueError("Incorrect number of archived solutions")
    summary = []
    for group, cases in [("pinned", pinned), ("catalog", catalog), ("stream", stream)]:
        fields = ["wide"] if group == "stream" else ["held", "wide"]
        for field in fields:
            hits = [r for r in cases if r[field] == "checked"]
            summary.append(dict(group=group, sample=field, n=len(cases),
                                tried=sum(r["id"] in attempts for r in cases),
                                archived=sum(r["entry"] != "nil" for r in cases), checked=len(hits),
                                wrong=sum(r[field] == "wrong" for r in cases),
                                deployed=sum(int(r["general"]) or int(r["witness"]) for r in hits),
                                general=total(hits, "general"), witness=total(hits, "witness")))
    save(out, "recovery", summary)
    save(out, "catalog", catalog)
    return total(rows, "judge")


def expected_names(entries, arm):
    active = {r["name"] for r in entries if int(r["active"])}
    if arm in ("cold", "empty", "policy"):
        return set()
    if arm in ("witness", "general"):
        return {r["name"] for r in entries if int(r[arm])}
    if arm.startswith("omit-") or arm == "no-contexts":
        removed = ({arm[5:]} if arm.startswith("omit-") else
                   {r["name"] for r in entries if r["kind"] == "context"})
        for r in entries:  # topological order, including indirect callers
            if names(r["deps"]) & removed:
                removed.add(r["name"])
        return active - removed
    return active


def load_score(folder):
    manifest = json.loads((folder / "score.json").read_text())
    SCORING["verified_report"](folder / "info")
    entries = table(folder / "info/entries.tsv")
    active = {r["name"] for r in entries if int(r["active"])}
    expected = set(manifest["arms"])
    if manifest["ablations"]:
        expected.update("omit-" + name for name in active)
    if not {"cold", "full"} <= expected:
        raise ValueError("Pairing requires cold and full")
    reports = json.loads((folder / "totals.json").read_text())
    if sorted(expected) != sorted(r["arm"] for r in reports):
        raise ValueError("Missing or duplicate arms")
    arms, setup = {}, {}
    for report in reports:
        arm = report["arm"]
        src = folder / arm
        if SCORING["verified_report"](src) != report:
            raise ValueError(f"Inconsistent report for {arm}")
        setup[arm], = table(src / "setup.tsv")
        actual = names(setup[arm]["names"])
        if actual != expected_names(entries, arm) or names(setup[arm]["removed"]) != active - actual:
            raise ValueError(f"Inconsistent scope for {arm}")
        rows = table(src / "tasks.tsv")
        arms[arm] = {r["task"]: r for r in rows}
        if (len(arms[arm]) != report["tasks"] or len(rows) != report["tasks"]
                or sum(r["verdict"] == "checked" for r in rows) != report["checked"]
                or sum(r["verdict"] == "wrong" for r in rows) != report["wrong"]
                or any(not 0 <= int(r["search"]) <= manifest["budget"] or not names(r["used"]) <= actual
                       or r["verdict"] not in {"checked", "wrong", "miss"} for r in rows)
                or total(rows, "search") != report["search"] or total(rows, "verification") != report["verification"]):
            raise ValueError(f"Invalid task results for {arm}")
    keys = sorted(arms["cold"])
    if any(sorted(rows) != keys for rows in arms.values()):
        raise ValueError("Different tasks across arms")
    if "empty" in arms:
        for key in keys:
            for field in ("verdict", "program", "search", "verification", "winner", "status"):
                if arms["cold"][key][field] != arms["empty"][key][field]:
                    raise ValueError(f"Dormant entry changed {field} on {key}")
    return manifest, entries, arms, setup


def task_groups(keys, index):
    groups = {"all": keys}
    for stream in sorted({k.split("-")[0] for k in keys}):
        subset = [k for k in keys if k.startswith(stream + "-")]
        groups[stream] = subset
        if index:
            for level in sorted({index[k]["depth"] for k in subset}):
                groups[f"{stream}-d{level}"] = [k for k in subset if index[k]["depth"] == level]
    return groups


def clusters(keys, index):
    grouped = defaultdict(list)
    for k in keys:
        grouped[k.split("-")[-1]].append(k)
    if index:
        for pair in grouped.values():
            if len(pair) != 2 or {key.split("-")[0] for key in pair} != {"transfer", "shift"}:
                raise ValueError(f"Unpaired expression {pair}")
            if index[pair[0]] != index[pair[1]]:
                raise ValueError(f"Mismatched replications {pair}")
    n = len(grouped)
    rng = np.random.default_rng(SEED)
    counts = rng.multinomial(n, np.full(n, 1 / n), size=DRAWS)
    return list(grouped.values()), counts


def interval(values, counts):
    means = counts @ np.asarray(values, dtype=np.int64)
    lo, hi = np.quantile(means, [0.025, 0.975])
    return int(round(lo)), int(round(hi))


def pair(base, arm, subset):
    before, after = [base[k] for k in subset], [arm[k] for k in subset]
    shared, gains, losses, new_wrong = [], [], [], []
    for a, b in zip(before, after):
        if a["verdict"] == b["verdict"] == "checked":
            shared.append((a, b))
        if b["verdict"] == "checked" != a["verdict"]:
            gains.append(b["task"])
        if a["verdict"] == "checked" != b["verdict"]:
            losses.append(b["task"])
        if b["verdict"] == "wrong" != a["verdict"]:
            new_wrong.append(b["task"])
    original = sum(int(a["search"]) for a, b in shared)
    current = sum(int(b["search"]) for a, b in shared)
    saved = total(before, "search") - total(after, "search")
    return dict(n=len(after), checked=sum(r["verdict"] == "checked" for r in after),
                wrong=sum(r["verdict"] == "wrong" for r in after),
                gains=len(gains), losses=len(losses), new_wrong=len(new_wrong),
                mutual=len(shared), common_base=original, common_arm=current,
                common_ratio=round(original / current, 6) if current else "",
                search=total(after, "search"), saved=saved,
                verification=total(after, "verification"), paid=sum(map(paid, after)),
                net_saved=sum(map(paid, before)) - sum(map(paid, after)), judge=total(after, "judge"),
                cpu=round(sum(real(r["cpu"]) for r in after), 5),
                seconds=round(sum(real(r["seconds"]) for r in after), 5), allocated=total(after, "allocated"),
                reserves=total(after, "reserve"), wake_banks=total(after, "wake-banks"),
                witness=total(after, "witness"), witness_cells=total(after, "witness-cells"),
                used=sum(bool(r["used"]) and r["verdict"] == "checked" for r in after),
                gained=",".join(gains), lost=",".join(losses), newly_wrong=",".join(new_wrong))


def paired_uncertainty(base, arm, resampling):
    groups, counts = resampling
    result = {}
    for name, measure in [("saved", lambda r: int(r["search"])), ("net_saved", paid),
                          ("more_checked", lambda r: -int(r["verdict"] == "checked")),
                          ("more_wrong", lambda r: -int(r["verdict"] == "wrong"))]:
        values = [sum(measure(base[k]) - measure(arm[k]) for k in group) for group in groups]
        result[name + "_low"], result[name + "_high"] = interval(values, counts)
    return result


def ledger_setup(row, arm):
    # The frozen model is restored once. An ablation which rebuilds the
    # vocabulary pays again; all other arms borrow or ignore that restore.
    return dict(restore=int(row["restore-cells"]),
                restore_seconds=real(row["restore-seconds"]),
                prepare_seconds=real(row["prepare-seconds"]),
                rebuild=int(row["vocab-cells"]) if arm == "wake" or arm.startswith("omit-") else 0)


def summarize(folder, earlier, out, manifest_index):
    manifest, entries, arms, setup = load_score(folder)
    jobs = table(folder / "info/jobs.tsv")
    training = int(jobs[-1]["total"])
    if manifest["diagnostic"]:
        index = {}
    else:
        if SCORING["sha"](manifest_index) != manifest["inputs"]["index.json"]:
            raise ValueError("Mismatched composition index")
        index = json.loads(manifest_index.read_text())
    out.mkdir(exist_ok=True, parents=True)
    birth_report(out, jobs, entries)
    judge = None
    if not manifest["diagnostic"]:
        judge = recovery_report(out, table(folder / "info/recovery.tsv"), jobs, index)
    keys = sorted(arms["cold"])
    parts = task_groups(keys, index)
    resampling = clusters(keys, index)
    base = arms["cold"]
    breakdown, comparisons, ablations, transitions = [], [], [], []

    def compare(label, reference, contender, config):
        result = dict(arm=label, **pair(reference, contender, keys),
                      **paired_uncertainty(reference, contender, resampling))
        result.update(ledger_setup(config, label))
        for group, subset in parts.items():
            if group != "all":
                breakdown.append(dict(arm=label, subset=group, **pair(reference, contender, subset)))
        transitions.extend(dict(arm=label, task=k, before=reference[k]["verdict"],
                                after=contender[k]["verdict"], before_cost=paid(reference[k]),
                                after_cost=paid(contender[k]), before_program=reference[k]["program"],
                                after_program=contender[k]["program"])
                           for k in keys if reference[k]["verdict"] != contender[k]["verdict"])
        return result

    for name in manifest["arms"]:
        comparisons.append(compare(name, base, arms[name], setup[name]))
    changes = {}
    for name in sorted(k for k in arms if k.startswith("omit-")):
        # Marginal effects use full as the control. Positive saved
        # means removing the entry reduced work.
        item = compare(name, arms["full"], arms[name], setup[name])
        item.update(removed=setup[name]["removed"])
        ablations.append(item)
    for name in ("replay", "policy", "general", "witness", "library", "flat",
                 "no-policy", "no-guards", "no-words", "no-theory", "dense", "no-conflicts",
                 "no-order", "no-degree", "rebuild", "wake", "no-relations", "relations",
                 "no-requirements", "guarded-requirements", "select-inputs", "open-calls", "same-trace", "no-calls",
                 "required-off", "required-reject", "required-first", "required-all",
                 "required-dependent", "no-contexts", "no-productions"):
        if name in arms:
            changes[name] = compare(name + "-to-full", arms[name], arms["full"], setup["full"])
    if earlier:
        prior, _, previous, _ = load_score(earlier)
        if any(prior[k] != manifest[k] for k in ("training", "budget", "limit", "diagnostic", "inputs", "scorer")):
            raise ValueError("Earlier checkpoint uses different inputs or scoring")
        prior_cost = int(table(earlier / "info/jobs.tsv")[-1]["total"])
        if prior_cost >= training or sorted(previous["full"]) != keys:
            raise ValueError("Expected the identical workload at an earlier time")
        changes["earlier"] = compare("earlier-to-full", previous["full"], arms["full"], setup["full"])
    for name in ("full", "cold"):
        if name not in arms:
            raise ValueError("Missing baseline or deployment")
    one = next(r for r in comparisons if r["arm"] == "full")
    saved = one["net_saved"]
    startup = training + one["restore"]
    eligible = one["gains"] >= one["losses"] and one["wrong"] <= sum(r["verdict"] == "wrong" for r in base.values())
    summary = dict(draws=DRAWS, bootstrap_seed=SEED, expressions=len(resampling[0]),
                   seed=manifest["settings"]["seed"], transport=manifest["settings"]["transport"],
                   checkpoint=manifest["checkpoint"], diagnostic=manifest["diagnostic"],
                   work=training, seconds=real(jobs[-1]["wall"]),
                   active=total(entries, "active"), recovered=int(jobs[-1]["solved"]), recovery_checks=judge,
                   workload=len(keys), net_once=saved - startup, no_aggregate_regression=eligible,
                   break_even_workloads=math.ceil(startup / saved) if saved > 0 else None,
                   break_even_tasks=math.ceil(startup * len(keys) / saved) if saved > 0 else None,
                   full=one)
    save(out, "arms", comparisons)
    save(out, "ablations", ablations)
    save(out, "to-full", list(changes.values()))
    save(out, "breakdown", breakdown)
    save(out, "transitions", transitions)
    (out / "summary.json").write_text(json.dumps(summary, sort_keys=True, indent=2) + "\n")
    print(f'{folder} ({len(keys)} cases, {len(ablations)} ablations)')
    for row in comparisons:
        print(f'{row["arm"]:15} {row["checked"]:4} checked {row["wrong"]:3} wrong '
              f'+{row["gains"]}/-{row["losses"]} {row["paid"]:>15,} paid search and verification')
    print(f'Training {training:,} cells, net once after restore {saved - startup:,} cells.')


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("score", type=Path)
    p.add_argument("--earlier", type=Path)
    p.add_argument("--out", type=Path)
    p.add_argument("--index", type=Path, default=SCORING["DATA"] / "index.json")
    opts = p.parse_args()
    summarize(opts.score, opts.earlier, opts.out or opts.score / "summary", opts.index)
