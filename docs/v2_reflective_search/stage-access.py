"""Score two allocations of relation search on frozen, checksum-verified curricula."""
from argparse import ArgumentParser
from concurrent.futures import ThreadPoolExecutor
from itertools import product
from pathlib import Path
import json
import runpy
import subprocess
import tarfile
import time
from types import SimpleNamespace

HERE = Path(__file__).resolve().parent
info = runpy.run_path(str(HERE / "inference.py"))
RR = info["RR"]


def targets():
    for phase in info["PHASES"]:
        for stream, seed, arm in product(info["STREAMS"], info["SEEDS"], ("rel", "basic")):
            # The pass1 identities include stream-specific manifest hashes.
            # Only their decisions agree across streams.
            if phase == "state" or stream == "directA":
                yield phase, stream, seed, arm


def original(prefix, stream, arm, seed):
    return Path(prefix + "-" + stream).resolve() / "v2/gates/results" / (arm + str(seed))


def run_one(spec, mode, opts):
    phase, stream, seed, arm = spec
    run = original(opts.prefix, stream, arm, seed)
    src = run.parents[2]
    tools = runpy.run_path(str(src / "gates/x5.py"))
    raw = (run / "manifest.json").read_text()
    settings = json.loads(raw)["settings"]
    actual, code = tools["fingerprint"](SimpleNamespace(sbcl="sbcl", **settings))
    assert raw == actual and seed == settings["seed"] and settings["relations"] == (arm=="rel")
    src_state = run / (phase + ".sexp")
    tools["verify_checkpoint"](src_state)
    kernel = opts.confirm if mode == "confirm" else opts.kernel
    for kind in ("transfer", "shift"):
        p = Path("gates/results/tasks/x5") / (kind + ".sexp")
        assert (src / p).read_bytes() == (kernel / p).read_bytes()
    name = "-".join(map(str, (*spec, mode)))
    dest = opts.folder.resolve() / name
    dest.mkdir()
    cmd = ["sbcl", "--dynamic-space-size", "8000", "--script", "gates/x5-score.lisp",
           str(src_state), code, str(dest) + "/", "full", "-", "0", "1", "5000000", "0", "0", "1",
           "1" if mode == "confirm" else mode]
    start = time.monotonic()
    with (dest / "run.log").open("w") as out:
        subprocess.run(cmd, cwd=kernel, stdout=out, stderr=subprocess.STDOUT, check=True)
    print(name, round(time.monotonic()-start, 2), flush=True)


def report(opts):
    results, summary, gains, files, changes = [], [], [], [], []
    index = json.loads((opts.kernel / "gates/results/tasks/x5/index.json").read_text())
    t = runpy.run_path(str(opts.kernel / "gates/x5-summary.py"))
    for spec in targets():
        phase, stream, seed, arm = spec
        case = dict(checkpoint=phase, stream=stream, seed=seed, arm=arm)
        run = original(opts.prefix, stream, arm, seed)
        source = run / "score" / phase / ("full" if arm=="rel" else "relations")
        rows = t["table"](source / "tasks.tsv")
        setup, = t["table"](source / "setup.tsv")
        before = {r["task"]:r for r in rows}
        assert len(rows) == len(before) == 480
        for mode in ("1", "prefix", "shared"):
            dest = opts.folder / "-".join(map(str, (*spec, mode)))
            files.append(dest)
            assert not (dest / "run.log").read_bytes()
            current, = t["table"](dest / "setup.tsv")
            for name, value in setup.items():
                assert "seconds" in name or current[name] == value
            records = t["table"](dest / "tasks.tsv")
            after = {r["task"]:r for r in records}
            assert after.keys() == before.keys() and len(records) == 480
            assert all(t["names"](r["used"]) <= t["names"](setup["names"]) for r in records)
            if mode == "shared" and opts.confirm:
                # Repeat the exact intervention on the same state using
                # the ordinary ON switch of the retained implementation.
                check = opts.folder / "-".join(map(str, (*spec, "confirm")))
                files.append(check)
                assert not (check / "run.log").read_bytes()
                other, = t["table"](check / "setup.tsv")
                assert all("seconds" in k or v == other[k] for k, v in current.items())
                assert RR["stable"](records) == RR["stable"](t["table"](check / "tasks.tsv")), spec
            if mode == "1":
                assert RR["stable"](records) == RR["stable"](rows), spec
            else:
                for r in RR["stable"](records):
                    results.append(dict(**case, mode=mode, **r))
                    key = r["task"]
                    left = before[key]
                    if any(left[k] != r[k] for k in ("program", "verdict", "winner")):
                        changes.append(dict(**case, mode=mode, task=key, recipe=index[key]["expression"],
                            old=left["program"], new=r["program"], before=left["verdict"], after=r["verdict"],
                            prior_route=left["winner"], new_route=r["winner"]))
            summary.append(info["totals"](t, after, current, **case, mode=mode))
            gains.append(info["paired"](t, before, after, sorted(after), **case, mode=mode))
    opts.out.mkdir(parents=True, exist_ok=True)
    write = runpy.run_path(str(HERE / "service-report.py"))["write"]
    for name, records in (("cases.tsv.xz", results), ("summary.tsv", summary),
                          ("paired.tsv", gains), ("changes.tsv", changes)):
        write(opts.out / name, records)
    if getattr(opts, "pack", None):
        with tarfile.open(opts.pack, "x:xz") as archive:
            for d in files:
                for file in ("run.log", "tasks.tsv", "setup.tsv"):
                    src = d / file
                    record = tarfile.TarInfo(src.relative_to(opts.folder).as_posix())
                    record.size = src.stat().st_size
                    with src.open("rb") as f:
                        archive.addfile(record, f)


if __name__ == "__main__":
    p = ArgumentParser(description=__doc__)
    p.add_argument("prefix", help="training directories up to the dash before directA")
    p.add_argument("kernel", type=Path)
    p.add_argument("folder", type=Path)
    p.add_argument("--jobs", type=int, default=2)
    p.add_argument("--out", type=Path, help="rebuild tables only")
    p.add_argument("--pack", type=Path, help="retain raw comparisons after checking")
    p.add_argument("--confirm", type=Path, help="run or verify a separate repeat from this build")
    opts = p.parse_args()
    if opts.out:
        report(opts)
    else:
        opts.folder.mkdir(parents=True, exist_ok=bool(opts.confirm))
        tasks = list(product(targets(), ("confirm",) if opts.confirm else ("1", "prefix", "shared")))
        with ThreadPoolExecutor(max_workers=opts.jobs) as pool:
            list(pool.map(lambda pair: run_one(*pair, opts), tasks))
