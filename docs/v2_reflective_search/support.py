"""Fit and test the Stage 1 distributional guards. Use a fresh output directory."""

import argparse
import csv
import lzma
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import random
import statistics
import subprocess
import time

LISP = Path(__file__).with_name("input-support.lisp").resolve()


def run(out, root, jobs, predictive=False, contrastive=False):
    strategy = 'contrastive.lisp' if contrastive else 'predictive.lisp'
    predictive = predictive or contrastive
    out.mkdir(parents=True)
    cmd = ["sbcl", "--noinform", "--dynamic-space-size", "7000", "--script",
           str(LISP.with_name(strategy) if predictive else LISP), "load-only", f"snapshot={out}/training.sexp", f"model={out}/model.sexp"]

    def worker(i):
        with (out / f"{i}.log").open("x") as log:
            args = (["diagnose", f"out={out}/dry.tsv"] if i == "diagnose" else [i] if isinstance(i, str) else
                    ["predict" if predictive else "paired", f"shard={i}", f"n={jobs}", f"out={out}/{i}.tsv"])
            subprocess.run(cmd + args, check=True, stdout=log, stderr=subprocess.STDOUT, cwd=root)
    if predictive:
        worker("learn")
        worker("diagnose")
        print((out / "learn.log").read_text(), (out / "diagnose.log").read_text(), flush=True)
    else:
        worker("fit")
        worker("profile")
        print((out / "fit.log").read_text(), (out / "profile.log").read_text(), flush=True)
    with ThreadPoolExecutor(max_workers=jobs) as pool:
        list(pool.map(worker, range(jobs)))


def vector(row):
    return (int(row["verdict"] == "sound"), int(row["verdict"] == "impostor"),
            int(row["search"]) + int(row["charged"]),
            int(row["checked"]) + int(row["charged"]))


def summarize(out):
    pairs = {}
    for p in sorted(out.glob("[0-9]*.tsv")):
        with p.open() as f:
            for r in csv.DictReader(f, delimiter="\t"):
                pair = pairs.setdefault((r["suite"], int(r["idx"])), {})
                arm = int(r["action"])
                assert arm not in pair
                pair[arm] = r
    with (out / "decisions.tsv").open("w") as f:
        writer = csv.DictWriter(f, next(iter(pairs.values()))[0].keys(), delimiter="\t", lineterminator="\n")
        writer.writeheader()
        for key, pair in sorted(pairs.items()):
            for field in ("task", "family", "density", "bits", "weak", "fold", "proposed", "admit", "charged"):
                assert pair[0].get(field) == pair[1].get(field)
            writer.writerows([pair[0], pair[1]])
    for suite, count in [("1darc-xfer", 900), ("eclist", 217), ("lf250", 250)]:
        group = [pairs[suite, i] for i in range(count)]
        for field in (["proposed", "admit"] if "proposed" in group[0][0] else ["admit"]):
            print(field, end=" ")
            report_switch(suite, group, field)


def report_switch(suite, group, field):
    count = len(group)
    active = [i for i, pair in enumerate(group) if int(pair[0][field])]
    off, on = ([vector(pair[a]) for pair in group] for a in range(2))
    deltas = [tuple(b-a for a, b in zip(left, right)) for left, right in zip(off, on)]
    base = tuple(map(sum, zip(*off)))

    def score(ids):
        return tuple(x + sum(deltas[i][j] for i in ids) for j, x in enumerate(base))

    learned = score(active)
    lost = [group[i][0]["task"] for i in active if deltas[i][0] < 0]
    print(f"{suite} {len(active)}/{count} screen on. Sound, wrong, search, charged")
    families = {}
    for i, pair in enumerate(group):
        families.setdefault(pair[0]["family"], []).append(int(i in active))
    n90 = sum(10 * sum(g) >= 9 * len(g) for g in families.values())
    print(f"  >=90% coverage on {n90}/{len(families)} families. "
          f"Full coverage on {sum(all(g) for g in families.values())}.")
    print("never", base, "always", score(range(count)), "screen", learned, "losses", lost)
    rng = random.Random(20261211)
    null = [score(rng.sample(range(count), len(active))) for _ in range(10000)]
    for j, measure in enumerate(["sound", "wrong", "search", "charged"]):
        v = sorted(x[j] for x in null)
        tail = sum((x >= learned[j] if not j else x <= learned[j]) for x in v)
        print(f"  {measure} placebo mean {statistics.mean(v):.3f} range95 [{v[249]}, {v[9749]}] "
              f"fraction at least as good {(tail+1)/10001:.5f}")


def pooled(path):
    """Post hoc. Compare the domain blind and domain informed shuffles."""
    by_task = {}
    with (lzma.open(path, "rt") if path.suffix == ".xz" else path.open()) as f:
        for row in csv.DictReader(f, delimiter="\t"):
            pair = by_task.setdefault((row["suite"], int(row["idx"])), {})
            action = int(row["action"])
            assert action not in pair
            pair[action] = row
    sizes = {"1darc-xfer": 900, "eclist": 217, "lf250": 250}
    assert set(by_task) == {(s, i) for s, n in sizes.items() for i in range(n)}
    rows = []
    for suite, count in sizes.items():
        group = [by_task[suite, i] for i in range(count)]
        for pair in group:
            for key in ("task", "family", "admit", "proposed", "charged"):
                assert pair[0][key] == pair[1][key]
        fee = sum(int(p[0]["charged"]) for p in group)
        print(suite, "fee", fee, "never (without screen)", sum(int(p[0]["checked"]) for p in group))
        report_switch(suite, group, "admit")
        rows.extend(group)
    for key in ("admit", "proposed"):
        print(key, end=" ")
        report_switch("all", rows, key)


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("out", type=Path)
    cli.add_argument("--kernel", type=Path, default=Path(__file__).resolve().parents[2] / "v2")
    cli.add_argument("--jobs", type=int, default=8)
    variants = cli.add_mutually_exclusive_group()
    variants.add_argument("--predictive", action="store_true")
    variants.add_argument("--contrastive", action="store_true")
    variants.add_argument("--pooled", action="store_true", help="Pass decisions.tsv or its xz archive as out")
    cli.add_argument("--analyze", action="store_true")
    opts = cli.parse_args()
    out = opts.out.resolve()
    if opts.pooled:
        return pooled(out)
    t = time.monotonic()
    if not opts.analyze:
        run(out, opts.kernel, opts.jobs, opts.predictive, opts.contrastive)
        print(f"{time.monotonic() - t:.2f} elapsed seconds")
    summarize(out)


if __name__ == "__main__":
    main()
