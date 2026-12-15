"""Audit every first-use comparison and all later removals in order."""
import argparse
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
import csv
import io
from pathlib import Path
import runpy
import sys

HERE = Path(__file__).resolve().parent
LAB = runpy.run_path(str(HERE / "credit.py"))
ORDERS = (4195, 6329)
ENDS = (192, 384, 768, 1536)
ARMS = ("wide", "called", *(f"keep{i}" for i in ENDS), "random", "early", "plain", "trial1", "trial5")
outcome, support, work, total = (LAB[k] for k in ("outcome", "support", "work", "total"))


def run(folder, seed, arm):
    return LAB["load_run"](folder, seed, arm, "receipt")


def positive(a, b, name):
    return outcome(a) == 1 and name in support(a) and LAB["benefit"]([(a, b)])


def validate(row, phase, window, step, subject, i, names, omit="nil"):
    assert row["phase"] == phase and int(row["window"]) == window and int(row["pass"]) == step
    assert row["subject"] == subject and row["omitted"] == omit and int(row["id"]) == i
    assert int(row["size"]) == len(names) - int(omit != "nil") and support(row) <= set(names)
    assert work(row) <= (window if phase == "panel" else 5_000_000)


def bill(rows):
    return total(rows, "paid") + total(rows, "judge")


def audit(folder, seed, prior):
    raw, log = run(folder, seed, "collect")
    file = folder / f"receipt-{seed}.sexp"
    groups = LAB["RECORD"]("(:models " + file.read_text() + ")")[":models"]
    sets = {k[1:]: names for k, *names in groups}
    assert set(sets) == set(ARMS[:-2])
    old = LAB["RECORD"]("(:models " + (prior / f"credit-{seed}-prepared.sexp").read_text() + ")")[":models"]
    earlier = {k[1:]: names for k, *names in old}
    bank = sets["wide"]
    assert earlier["wide"] == bank and len(bank) == len(set(bank)) and sets["plain"] == []
    # The first 384 exposures can be matched exactly against two different
    # phases of the earlier study. Its random omission had a separate PRNG.
    reference = {(r["id"], r["omitted"]): r for a in ("collect", "wide")
                 for r in LAB["load_run"](prior, seed, a)[0]}
    for r in raw:
        if r["phase"] == "expose" and (int(r["id"]) < 192 or (int(r["id"]) < 384 and r["omitted"] == "nil")):
            ref = reference[(r["id"], r["omitted"])]
            assert all(ref[k] == r[k] for k in ("size", "used", "program", "work", "paid", "judge", "status"))

    seen, uses = set(), {}
    it = iter(raw)
    rows, logs, full, omit = [], [], [], []
    start = 0
    for end in ENDS:
        for i in range(start, end):
            a = next(it)
            validate(a, "expose", 0, 0, "nil", i, bank)
            full.append(a)
            if outcome(a) != 1:
                continue
            seen |= support(a)
            for nm in bank:
                if nm not in uses and nm in support(a):
                    b = next(it)
                    validate(b, "expose", 0, 0, nm, i, bank, nm)
                    omit.append(b)
                    if positive(a, b, nm):
                        uses[nm] = i
        start = end
        names = [nm for nm in bank if nm in uses]
        step, reviewed = 0, []
        while names:
            step += 1
            keep = []
            for nm in names:
                a, b = next(it), next(it)
                validate(a, "review", end, step, nm, uses[nm], names)
                validate(b, "review", end, step, nm, uses[nm], names, nm)
                reviewed.extend((a, b))
                passed = positive(a, b, nm)
                if passed:
                    keep.append(nm)
                logs.append([seed, end, step, nm, uses[nm], len(names), int(nm in support(a)),
                             a["status"], b["status"], work(a), work(b), int(passed)])
            if names == keep:
                break
            names = keep
        assert sets[f"keep{end}"] == names
        rows.append([seed, end, sum(outcome(a) == 1 for a in full), sum(outcome(a) < 0 for a in full),
                     len(seen), len(omit), len(uses), step, len(reviewed) // 2, len(names), log[":before"],
                     bill(full), bill(omit), bill(reviewed), bill(omit) + bill(reviewed)])
    assert next(it, None) is None
    assert sets["called"] == [n for n in bank if n in seen]
    assert sets["early"] == bank[:len(names)] and len(sets["random"]) == len(names)
    assert sets["random"] == [n for n in bank if n in sets["random"]]
    assert sum(r[13] for r in rows) + bill(omit) + bill(full) == bill(raw)
    for arm in ("trial1", "trial5"):
        sets[arm] = earlier[arm]
    prepared = "(" + " ".join(f"(:{k} {' '.join(names)})" for k, names in sets.items()) + ")\n"
    return sets, prepared, log, rows, logs


def stats(rows, reference):
    paired = list(zip(rows, reference, strict=True))
    both = [(a, b) for a, b in paired if outcome(a) == outcome(b) == 1]
    better = sum(outcome(a) > outcome(b) for a, b in paired)
    worse = sum(outcome(a) < outcome(b) for a, b in paired)
    cheaper = total(rows, "work") < total(reference, "work") and sum(work(a) - work(b) for a, b in both) < 0
    dominates = not worse and (better > 0 or cheaper)
    return [sum(outcome(a) == 1 for a in rows) - len(both), sum(outcome(b) == 1 for b in reference) - len(both),
            better, worse, int(dominates), sum(work(b) for a, b in both), sum(work(a) for a, b in both)]


def report(folder, prior):
    files = {k: io.StringIO() for k in ("summary", "collection", "review")}
    out, fees, verdicts = (csv.writer(f, delimiter="\t", lineterminator="\n") for f in files.values())
    fields = "gain loss better worse dominates prior_both both".split()
    out.writerow(["seed", "arm", "split", "names", "checked", "wrong", "work", "paid", "judge", "cpu_us",
                  *fields, *("plain_" + k for k in fields)])
    fees.writerow(("seed end checked wrong called probes proved passes rechecks retained archive base "
                   "omissions review extra").split())
    verdicts.writerow("seed end pass name task scope used with without price removed kept".split())
    for seed in ORDERS:
        sets, text, source, rows, logs = audit(folder, seed, prior)
        fees.writerows(rows)
        verdicts.writerows(logs)
        assert (folder / f"receipt-{seed}-prepared.sexp").read_text() == text
        samples = defaultdict(dict)
        for arm in ARMS:
            data, log = run(folder, seed, arm)
            assert log[":before"] == source[":before"] and log[":archive"] == source[":archive"]
            pos = 0
            for split, ids, cap in (("panel1", range(64), 1_000_000), ("panel5", range(64), 5_000_000),
                                    ("stream", range(1536, 2000), 0)):
                part = data[pos:pos + len(ids)]
                for i, r in zip(ids, part, strict=True):
                    validate(r, "panel" if cap else "test", cap, 0, "nil", i, sets[arm])
                samples[split][arm] = part
                pos += len(ids)
            assert pos == len(data)
        for split, table in samples.items():
            for arm, data in table.items():
                if arm == "trial" + split[-1]:
                    assert stats(data, table["plain"])[4] or not sets[arm]
                out.writerow([seed, arm, split, len(sets[arm]), sum(outcome(r) == 1 for r in data),
                              sum(outcome(r) < 0 for r in data),
                              *(total(data, k) for k in ("work", "paid", "judge", "cpu_us")),
                              *stats(data, table["wide"]), *stats(data, table["plain"])])
    return {k: stream.getvalue() for k, stream in files.items()}


def prepare(folder, seed, prior):
    text = audit(folder, seed, prior)[1]
    (folder / f"receipt-{seed}-prepared.sexp").write_text(text)


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("folder", type=Path)
    cli.add_argument("--work", type=Path)
    cli.add_argument("--prior", type=Path, default=HERE / "results/credit")
    cli.add_argument("--jobs", type=int, default=4)
    action = cli.add_mutually_exclusive_group()
    action.add_argument("--tables-only", action="store_true")
    action.add_argument("--prepare", action="store_true")
    o = cli.parse_args()
    folder = o.folder.resolve()
    if o.prepare:
        for n in ORDERS:
            prepare(folder, n, o.prior)
        sys.exit()
    if o.work and not o.tables_only:
        folder.mkdir(parents=True)
        with ThreadPoolExecutor(max_workers=o.jobs) as pool:
            for arms in (["collect"], ARMS):
                jobs = [pool.submit(LAB["trial"], folder, o.work.resolve(), n, arm, "receipt")
                        for n in ORDERS for arm in arms]
                for job in jobs:
                    job.result()
                if "collect" in arms:
                    for n in ORDERS:
                        prepare(folder, n, o.prior)
    for name, data in report(folder, o.prior).items():
        table = folder / (name + ".tsv")
        if o.tables_only:
            assert table.read_text() == data
            print("Verified", name)
        else:
            table.write_text(data)
