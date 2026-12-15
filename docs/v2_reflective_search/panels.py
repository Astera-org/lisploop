"""Verify the enlarged-panel price, admissions, omissions and paired outcomes."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import csv
import io
from pathlib import Path
import runpy
import subprocess

HERE = Path(__file__).resolve().parent
SPLIT = runpy.run_path(str(HERE / "split.py"))
CREDIT = runpy.run_path(str(HERE / "credit.py"))
LOAD, RECORD, improves = (SPLIT[k] for k in ("LOAD", "RECORD", "IMPROVES"))
ORDERS = CREDIT["ORDERS"]
SIZES = {"base": 64, "same": 64, "long": 192, "both": 256}


def audit(folder, seed, method, served, credit, variant=None, reference=None):
    header, init, *choices, finish, price, review, test = LOAD(folder / (variant or f"panels-{seed}-{method}"))
    size = SIZES[method]
    assert (header[":seed"], header[":mode"], header[":size"]) == (seed, ":" + method, size)
    past = LOAD(served / f"served-{seed}-only-1")
    if reference is None:
        stream, bill = CREDIT["load_run"](credit, seed, "trial1")
        assert header[":before"] == bill[":before"]
        reference = [(":" + r["status"], ".", int(r["work"])) for r in stream]
    assert RECORD(init[":start"])[":proposed"] == RECORD(past[1][":start"])[":proposed"]
    path = [tuple(x for pair in event.items() for x in pair) for event in choices]
    count = SPLIT["audit_path"](path, size=size)
    assert 0 < price[":trials"] <= count + 2 and price[":hits"] > 0 and price[":misses"] > 0
    names, plain, full = (review[k] for k in (":active", ":plain", ":full"))
    assert names == finish[":active"] and sorted(names) == sorted(finish[":admitted"])
    assert not SPLIT["audit_vector"](plain, finish[":before"], 1_000_000, size)
    assert not SPLIT["audit_vector"](full, finish[":after"], 1_000_000, size)
    assert (not names and plain == full) or improves(full, plain)
    assert tuple(k for k, *_ in review[":minus"]) == names
    for _, *without in review[":minus"]:
        assert len(without) == size and all(0 <= t[2] <= 1_000_000 for t in without)
        assert improves(full, without)
    scores = test[":scores"]
    assert len(scores) == len(reference) == 192 and all(0 <= x[2] <= 5_000_000 for x in scores)
    if method == "base" and not variant:
        assert init == past[1] and finish == RECORD(past[2][":finish"])
        assert choices == [RECORD(event) for event in past[3][":path"][:-1]]
        assert names == past[4][":witness"] and full == past[4][":verdicts"]
        assert list(scores) == reference
    both = [(a, b) for a, b in zip(reference, scores, strict=True) if a[0] == b[0] == ":checked"]
    def right(group):
        return sum(t[0] == ":checked" for t in group)

    def wrong(group):
        return sum(t[0] == ":wrong" for t in group)

    data = [seed, method, size, count, len(names), right(plain), wrong(plain), right(full), wrong(full),
            price[":fees"], review[":work"], price[":cpu-us"], right(scores), wrong(scores),
            right(scores) - len(both), right(reference) - len(both), sum(a[2] for a, _ in both),
            sum(b[2] for _, b in both), sum(t[2] for t in scores), test[":work"]]
    return data, plain


def table(folder, served, credit):
    buf = io.StringIO()
    out = csv.writer(buf, delimiter="\t", lineterminator="\n")
    out.writerow(("seed method panel decisions names cold cold_wrong selected selected_wrong fees recheck cpu_us "
                  "checked wrong gain loss prior_both both search paid").split())
    for seed in ORDERS:
        base = {}
        for method in SIZES:
            record, base[method] = audit(folder, seed, method, served, credit)
            out.writerow(record)
        assert base["base"] + base["long"] == base["both"] and base["same"] == base["long"][:64]
    return buf.getvalue()


def launch(folder, work, seed, method):
    name = folder / f"panels-{seed}-{method}"
    tree = "gradedserved" if seed in (1877, 6217) else "served"
    with name.with_suffix(".sexp").open("x") as f, name.with_suffix(".log").open("x") as log:
        subprocess.run(["sbcl", "--noinform", "--dynamic-space-size", "6900", "--script",
                        HERE / "panels.lisp", str(seed), method, "unused"], cwd=work / tree / "v2",
                       check=True, stdout=f, stderr=log)


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("folder", type=Path)
    cli.add_argument("--work", type=Path)
    cli.add_argument("--prior", type=Path, default=HERE / "results")
    cli.add_argument("--jobs", type=int, default=4)
    cli.add_argument("--tables-only", action="store_true")
    opt = cli.parse_args()
    folder = opt.folder.resolve()
    if opt.work and not opt.tables_only:
        folder.mkdir(parents=True)
        with ThreadPoolExecutor(max_workers=opt.jobs) as pool:
            tasks = [pool.submit(launch, folder, opt.work.resolve(), n, m) for n in ORDERS for m in SIZES]
            for t in tasks:
                t.result()
    data = table(folder, opt.prior / "served", opt.prior / "credit")
    file = folder / "summary.tsv"
    if opt.tables_only:
        assert file.read_text() == data
        print("Verified", file.name)
    else:
        file.write_text(data)
