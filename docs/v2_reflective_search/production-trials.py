"""Reprice a prepared grammar on the rotating model and deployment samples."""
from argparse import ArgumentParser
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import runpy

D = Path(__file__).resolve().parent
R = runpy.run_path(str(D / "production-deploy.py"))
X = runpy.run_path(str(D / "scope-fit.py"))
read, write = R["read"], R["write"]
BUDGETS = (1000000, 5000000)
ARMS = ("off", "prefix", "prepared")
RANK = {"checked": 1, "miss": 0, "wrong": -1}


def validate(o, name):
    summary = []
    path = o.raw / (name + ".tsv")
    if o.kernel:
        state, digest = X["origin"](o, name)
        calls = "1" if name[0] in "of" else "0"
        X["checked_program"]([D / "production-trials.lisp", state, digest, calls, path],
                             o.kernel, o.raw / (name + ".log"))
    if o.reference:
        assert path.read_bytes() == (o.reference / path.name).read_bytes()
    results = read(path)
    assert len(results) == 3 * (24 + 64 + 3) + 4
    all_rows = {}
    charges = {}
    decisions = {}
    for arm in ARMS:
        block = [z for z in results if z["arm"] == arm]
        costs = {z["answer"]: int(z["cells"]) for z in block if z["case"] == "cost"}
        assert 0 <= costs["setup"] < costs["screen"] < costs["total"]
        for cap, count, phase in zip(BUDGETS, (24, 64), ("screen", "total")):
            x = [z for z in block if int(z["cap"]) == cap and z["case"] != "keep"]
            assert len(x) == len(set(z["case"] for z in x)) == count
            assert all(0 <= int(z["cells"]) <= cap and z["answer"] in RANK for z in x)
            if phase == "total":
                assert set(z["case"] for z in all_rows[arm, BUDGETS[0]]).issubset(z["case"] for z in x)
            all_rows[arm, cap] = x
            charges[arm, cap] = costs[phase]
            if arm == "off":
                continue
            before = all_rows["off", cap]
            counts = Counter()
            for a, b in zip(before, x, strict=True):
                assert a["case"] == b["case"]
                u, v = RANK[a["answer"]], RANK[b["answer"]]
                s = int(a["cells"]) - int(b["cells"])
                counts.update(gains=v > u, losses=v < u, checked=v == 1, wrong=v == -1,
                              old_checked=u == 1, old_wrong=u == -1,
                              saved=s, common_saved=s if min(u, v) == 1 else 0)
            keep = bool(not counts["losses"] and
                        (counts["gains"] or (counts["common_saved"] > 0 and counts["saved"] > 0)))
            claim = [z for z in block if int(z["cap"]) == cap and z["case"] == "keep"]
            assert [z["answer"] for z in claim] == ["yes" if keep else "no"]
            assert int(claim[0]["cells"]) == costs[phase]
            decisions[arm, cap] = keep
            summary.append(dict(model=name, arm=arm, cap=cap, keep=int(keep), tasks=count,
                                **counts, setup=costs["setup"], baseline_bill=charges["off", cap],
                                cumulative_bill=costs[phase]))
    print(name, " ".join(f"{arm}/{cap}={int(value)}" for (arm, cap), value in decisions.items()), flush=True)
    return name, decisions, charges, summary


def score(o, trials):
    write(o.out / "panels.tsv", [x for _, _, _, items in trials for x in items])
    if not o.measurement:
        return
    ledger = []
    for table in ("tables", "stress"):
        source = read(o.measurement / table / "pairs.tsv") if table == "tables" else read(o.measurement / table / "paired.tsv")
        pairs = {(r["run"], r["after"]): r for r in source if r["before"] == "off" and r.get("panel", "held") == "held"}
        for arm in ARMS[1:]:
            for test in ("screen", "confirm", "deploy"):
                totals = Counter()
                for name, decisions, charges, _ in trials:
                    first = decisions[arm, BUDGETS[0]]
                    second = decisions[arm, BUDGETS[1]]
                    keep = {"screen": first, "confirm": first and second, "deploy": second}[test]
                    row = pairs[name, arm]
                    fee = charges["off", BUDGETS[1]] + charges[arm, BUDGETS[1]]
                    # Only a diagnostic bill. The original comparison can stop early.
                    totals.update(approved=int(keep), both_panels=fee, before=int(row["prior"]),
                                  old_wrong=int(row["prior_wrong"]), tasks=int(row["tasks"]),
                                  checked=int(row["checked" if keep else "prior"]),
                                  wrong=int(row["wrong" if keep else "prior_wrong"]))
                    for key in ("gains", "losses", "added_error", "fixed_error", "saved", "common_saved", "net"):
                        totals[key] += int(row[key]) if keep else 0
                ledger.append(dict(judging=table, method=arm, test=test, **totals))
    write(o.out / "choices.tsv", ledger)


if __name__ == "__main__":
    cli = ArgumentParser(description=__doc__)
    for k in ("raw", "out", "--kernel", "--functions", "--measurement", "--reference"):
        cli.add_argument(k, type=lambda s: Path(s).resolve())
    cli.add_argument("--jobs", type=int, default=2)
    opts = cli.parse_args()
    if bool(opts.kernel) != bool(opts.functions):
        cli.error("Supply both kernel and functions to rerun the study")
    # A full replay places its raw observations under the new report.
    # Claim the outer directory first, keeping both creation checks.
    opts.out.mkdir(parents=True)
    if opts.kernel:
        opts.kernel = opts.kernel / "v2"
        opts.releases = opts.functions / "v2/gates/results"
        opts.checkpoint = "h08"
        opts.raw.mkdir(parents=True)
    with ThreadPoolExecutor(max_workers=opts.jobs) as pool:
        score(opts, list(pool.map(lambda name: validate(opts, name), R["NAMES"])))

