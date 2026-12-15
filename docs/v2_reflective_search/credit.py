"""Validate the sparse counterfactual study and price both measurement and use."""
import argparse
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
import csv
import io
from pathlib import Path
import runpy
import subprocess
import sys

HERE = Path(__file__).resolve().parent
LIB = runpy.run_path(str(HERE / "groups.py"))
READ = runpy.run_path(str(HERE / "retrieve.py"))["read"]
RECORD = LIB["PARSER"]["properties"]
ORDERS = (4195, 6329, 1877, 6217)
ARMS = ("wide", "called", "direct", "net", "save", "random", "trial1", "trial5")
RANK = {"wrong": -1, "miss": 0, "checked": 1}


def outcome(row):
    return RANK[row["status"]]


def work(row):
    return int(row["work"])


def total(rows, name):
    return sum(int(r[name]) for r in rows)


def support(r):
    return set(r["used"].split(",")) if r["used"] else set()


def load_run(folder, seed, arm, study="credit"):
    stem = folder / f"{study}-{seed}-{arm}"
    rows = READ(stem.with_suffix(".tsv"))
    log = RECORD(stem.with_suffix(".log").read_text())
    assert log[":seed"] == seed and log[":method"] == ":" + arm
    counts = {k: v for k, dot, v in log[":counts"] if dot == "."}
    assert sum(counts.values()) == log[":paid"]
    assert counts[":run"] == total(rows, "paid") and counts[":judge"] == total(rows, "judge")
    for r in rows:
        assert 0 <= work(r) <= min(5_000_000, int(r["paid"]))
        assert (r["program"] != "nil") == (r["status"] != "miss") == (int(r["judge"]) > 0)
        assert r["omitted"] not in support(r)
    return rows, log


def delta(a, b):
    return outcome(a) - outcome(b)


def benefit(record):
    net = sum(delta(a, b) for a, b in record)
    common = sum(work(b) - work(a) for a, b in record if a["status"] == b["status"] == "checked")
    return net > 0 or (net == 0 and common > 0)


def receipt(seed, folder, prior):
    rows, bill = load_run(folder, seed, "collect")
    file = folder / f"credit-{seed}.sexp"
    options = RECORD("(:options " + file.read_text() + ")")[":options"]
    sets = {key[1:]: names for key, *names in options}
    assert tuple(sets) == ARMS[:6]
    bank = sets["wide"]
    assert len(bank) == len(set(bank))
    dates, direct, all_pairs = defaultdict(list), defaultdict(list), defaultdict(list)
    full, controls, used = [], [], set()
    for r in rows:
        dates[int(r["id"])].append(r)
    assert list(dates) == list(range(192))
    for base, *omissions in dates.values():
        assert base["omitted"] == "nil" and int(base["size"]) == len(bank) and support(base) <= set(bank)
        full.append(base)
        if base["status"] == "checked":
            used.update(support(base))
        drawn, = (r["omitted"] for r in omissions if r["control"] == "1")
        assert set(r["omitted"] for r in omissions) == support(base) | {drawn}
        assert len(omissions) == len(support(base) | {drawn})
        for other in omissions:
            nm = other["omitted"]
            assert nm in bank and support(other) <= set(bank)
            assert int(other["size"]) == len(bank) - 1
            all_pairs[nm].append((base, other))
            if nm in support(base):
                direct[nm].append((base, other))
            if nm == drawn:
                controls.append((base, other))
    assert len(controls) == 192
    net = [nm for nm in bank if benefit(all_pairs[nm])]
    assert sets["called"] == [nm for nm in bank if nm in used]
    assert sets["direct"] == [nm for nm in bank if benefit(direct[nm])]
    assert sets["net"] == net
    assert sets["save"] == [nm for nm in net if sum(work(b) - work(a) for a, b in all_pairs[nm]) > 0]
    assert len(sets["random"]) == len(net) and set(sets["random"]) <= set(bank)
    charges = {}
    for cap in (1, 5):
        path = prior / f"served-{seed}-only-{cap}"
        events = LIB["load"](path)
        review = LIB["tally"](events, seed)
        assert not events[4][":general"]
        charges[f"trial{cap}"] = review["vetting"]
        sets[f"trial{cap}"] = list(events[4][":witness"])
    picked = "(" + " ".join(f"(:{k} {' '.join(names)})" for k, names in sets.items()) + ")\n"
    # The receipt gives all omission evidence, not just interactions that helped.
    by_name = []
    for nm in bank:
        add = [b for _, b in all_pairs[nm]]
        by_name.append([seed, nm, len(direct[nm]), len(add), sum(delta(a, b) for a, b in all_pairs[nm]),
                        sum(work(b) - work(a) for a, b in all_pairs[nm]),
                        sum(1 for a, b in controls if b["omitted"] == nm and nm not in support(a) and delta(a, b) < 0),
                        *(int(nm in sets[k]) for k in ARMS[1:])])
    meta = [seed, len(bank), sum(r["status"] == "checked" for r in full), sum(r["status"] == "wrong" for r in full),
            len(rows) - 192, sum(len(v) for v in direct.values()), sum(delta(a, b) > 0 for a, b in controls),
            sum(delta(a, b) < 0 for a, b in controls), bill[":before"], total(full, "paid"), total(full, "judge"),
            total(rows, "paid") - total(full, "paid"), total(rows, "judge") - total(full, "judge"),
            bill[":paid"], charges["trial1"], charges["trial5"]]
    omissions = []
    for key, pairs in [("called", sum(direct.values(), [])), ("uniform", controls),
                       ("unused", [(a, b) for a, b in controls if b["omitted"] not in support(a)])]:
        same = [(a, b) for a, b in pairs if a["status"] == b["status"] == "checked"]
        omissions.append([seed, key, len(pairs), sum(delta(a, b) > 0 for a, b in pairs),
                          sum(delta(a, b) < 0 for a, b in pairs), len(same),
                          sum(work(a) < work(b) for a, b in same), sum(work(a) > work(b) for a, b in same),
                          sum(work(a) for a, _ in same), sum(work(b) for _, b in same)])
    return sets, picked, meta, by_name, bill, omissions


def summary(folder, prior):
    files = {k: io.StringIO() for k in ("summary", "collection", "operators", "omissions")}
    out, fees, impact, omitted = (csv.writer(f, delimiter="\t", lineterminator="\n") for f in files.values())
    out.writerow("seed arm names checked wrong gain loss prior_both both search paid judge cpu_us".split())
    fees.writerow(("seed names checked wrong omissions called random_better_with random_better_without "
                   "archive_cost base base_checks omission_work omission_checks total trial1 trial5").split())
    omitted.writerow("seed sample n better_with better_without common faster_with faster_without with without".split())
    impact.writerow(["seed", "name", "uses", "tests", "rank_gain", "saved", "indirect_harm", *ARMS[1:]])
    for seed in ORDERS:
        groups, picked, meta, by_name, start, stats = receipt(seed, folder, prior)
        omitted.writerows(stats)
        assert picked == (folder / f"credit-{seed}-prepared.sexp").read_text()
        fees.writerow(meta)
        impact.writerows(by_name)
        for arm in ARMS:
            rows, bill = load_run(folder, seed, arm)
            assert bill[":before"] == start[":before"] and bill[":archive"] == start[":archive"]
            assert [int(r["id"]) for r in rows] == list(range(192, 384))
            assert all(r["omitted"] == "nil" and support(r) <= set(groups[arm])
                       and int(r["size"]) == len(groups[arm]) for r in rows)
            if arm == "wide":
                baseline = rows
            pairs = [(a, b) for a, b in zip(baseline, rows) if a["status"] == b["status"] == "checked"]
            n = sum(r["status"] == "checked" for r in rows)
            out.writerow([seed, arm, len(groups[arm]), n, sum(r["status"] == "wrong" for r in rows),
                          n - len(pairs), sum(r["status"] == "checked" for r in baseline) - len(pairs),
                          sum(work(a) for a, _ in pairs), sum(work(b) for _, b in pairs),
                          *(total(rows, key) for key in ("work", "paid", "judge", "cpu_us"))])
    return {k: stream.getvalue() for k, stream in files.items()}


def prepare(path, seed, prior):
    data = receipt(seed, path, prior)[1]
    (path / f"credit-{seed}-prepared.sexp").write_text(data)


def trial(folder, work, seed, arm, source="credit"):
    tree = "gradedserved" if seed in (1877, 6217) else "served"
    study = folder / (f"{source}-{seed}.sexp" if arm == "collect" else f"{source}-{seed}-prepared.sexp")
    stem = folder / f"{source}-{seed}-{arm}"
    with stem.with_suffix(".tsv").open("x") as out, stem.with_suffix(".log").open("x") as err:
        subprocess.run(["sbcl", "--noinform", "--dynamic-space-size", "6900", "--script",
                        HERE / (source + ".lisp"), str(seed), arm, study], cwd=work / tree / "v2",
                       check=True, stdout=out, stderr=err)


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("folder", type=Path)
    cli.add_argument("--work", type=Path)
    cli.add_argument("--prior", type=Path, default=HERE / "results/served")
    cli.add_argument("--jobs", type=int, default=4)
    action = cli.add_mutually_exclusive_group()
    action.add_argument("--tables-only", action="store_true")
    action.add_argument("--prepare", action="store_true")
    o = cli.parse_args()
    folder = o.folder.resolve()
    if o.prepare:
        for seed in ORDERS:
            prepare(folder, seed, o.prior)
        sys.exit()
    if o.work and not o.tables_only:
        folder.mkdir(parents=True)
        with ThreadPoolExecutor(max_workers=o.jobs) as pool:
            for group in (["collect"], ARMS):
                jobs = [pool.submit(trial, folder, o.work.resolve(), n, arm) for n in ORDERS for arm in group]
                for job in jobs:
                    job.result()
                if "collect" in group:
                    for n in ORDERS:
                        prepare(folder, n, o.prior)
    for name, data in summary(folder, o.prior).items():
        table = folder / (name + ".tsv")
        if o.tables_only:
            assert table.read_text() == data
            print("Verified", name)
        else:
            table.write_text(data)
