"""Cross the catalog dictionaries and guidance, without resuming or editing any state."""
from argparse import ArgumentParser
from collections import defaultdict
import json
from pathlib import Path
import runpy
import subprocess
import tarfile
from types import SimpleNamespace

HERE = Path(__file__).resolve().parent
M = runpy.run_path(str(HERE / "inference.py"))
R = M["RR"]
PHASE = "pass1"
SCOPES = {
    (10193, "shared"): [a + "-" + b for a in ("new", "first", "second", "old") for b in ("plain", "prior")],
    (12409, "shared"): ["new", "old", "add-higher"],
    (12409, "earlier"): ["new", "old", "common", "drop-caller", "drop-higher", "old-expanded"],
}


def load(opts, seed, arm):
    source = opts.shared if arm == "shared" else opts.earlier
    run = source / "gates/results" / (("basic" if arm == "basic" else "rel") + str(seed))
    tools = runpy.run_path(str(source / "gates/x5-summary.py"))
    manifest = (run / "manifest.json").read_text()
    cfg = json.loads(manifest)["settings"]
    assert cfg["seed"] == seed and cfg["relations"] == (arm != "basic")
    raw, key = tools["SCORING"]["TRAIN"]["fingerprint"](SimpleNamespace(sbcl="sbcl", **cfg))
    assert raw == manifest
    x = R["verify_score"](tools, run, PHASE, key, ("relations" if arm == "basic" else "no-relations",))
    x.tools, x.run, x.key = tools, run, key
    return x


def cross(opts):
    opts.raw.mkdir(parents=True)
    for (seed, version), labels in SCOPES.items():
        root = opts.raw / f"{seed}-{version}"
        root.mkdir()
        a, b = (load(opts, seed, method) for method in ("rel", "shared"))
        for part in ("transfer", "shift"):
            task = Path("gates/results/tasks/x5") / (part + ".sexp")
            assert (opts.earlier / task).read_bytes() == (opts.shared / task).read_bytes()
        command = ["sbcl", "--script", HERE / "release-copies.lisp", a.run / "pass1.sexp",
                   b.run / "pass1.sexp", a.key, b.key, version, str(root) + "/"]
        with (root / "choices").open("x") as out:
            subprocess.run(command, cwd=opts.shared, stdout=out, check=True)
        assert {f.stem for f in root.glob("*.sexp")} == set(labels)
        for label in labels:
            dest = root / label
            dest.mkdir()
            command = ["sbcl", "--dynamic-space-size", "8000", "--script", "gates/x5-score.lisp",
                       root / (label + ".sexp"), "scoring-only", str(dest) + "/", "full", "-",
                       "0", "1", "5000000", "0", "0", "1", "1"]
            with (dest / "run.log").open("x") as out:
                subprocess.run(command, cwd=opts.shared, stdout=out, stderr=subprocess.STDOUT, check=True)
            print(seed, version, label, flush=True)


def log(records, t, x, rows, setup, **labels):
    base = x.arms["full"]
    ids = sorted(rows)
    assert len(ids) == 480 and ids == sorted(base)
    names = t["names"](setup["names"])
    assert all(t["names"](r["used"]) <= names and int(r["search"]) <= 5_000_000 for r in rows.values())
    records["arms"].append(dict(M["totals"](t, rows, setup, **labels), names=setup["names"]))
    for source in ("full", "library"):
        stats = M["paired"](t, x.arms[source], rows, ids, **labels, source=source)
        stats["corrected"] = sum(x.arms[source][k]["verdict"] == "wrong" and
                                  rows[k]["verdict"] == "checked" for k in ids)
        records["pairs"].append(stats)
    for k in ids:
        p, r = base[k], rows[k]
        if any(p[f] != r[f] for f in ("program", "verdict", "winner")):
            records["changes"].append(dict(**labels, task=k, before=p["verdict"], after=r["verdict"],
                old_winner=p["winner"], new_winner=r["winner"], old_used=p["used"], used=r["used"],
                before_program=p["program"], after_program=r["program"]))


def explain(records, x, folder, seed, arm):
    t = x.tools
    # The separate scoring directory repeats the info worker, using
    # exactly the same checkpoint, tests, budget and scoring build.
    spec = json.loads((x.here / "score.json").read_text())
    assert json.loads((folder / "score.json").read_text()) == dict(
        spec, arms=sorted(M["CONTROLS"]), ablations=arm in ("shared", "priority"))
    t["SCORING"]["verified_report"](folder / "info")
    for name in ("entries.tsv", "jobs.tsv", "recovery.tsv"):
        assert (folder/"info"/name).read_bytes() == (x.here/"info"/name).read_bytes()
    wanted = set(M["CONTROLS"])
    if arm in ("shared", "priority"):
        wanted.update("omit-" + k for k in x.active)
    data = json.loads((folder / "totals.json").read_text())
    assert sorted(r["arm"] for r in data) == sorted(wanted)
    for r in data:
        k = r["arm"]
        assert t["SCORING"]["verified_report"](folder / k) == r and r["tasks"] == 480
        x.setup[k], = t["table"](folder / k / "setup.tsv")
        x.arms[k] = R["READER"]["read_control"](t, folder, k, sorted(x.arms["full"]), x.items)
    for k in ("full", "library", *sorted(wanted)):
        log(records, t, x, x.arms[k], x.setup[k], seed=seed, training=arm, test="control", mode=k)
    if arm in ("shared", "priority"):
        x.stats = dict(run=arm+str(seed), hour="pass1")
        records["omissions"].extend(R["RET"]["relevance"](t, x))


def report(opts):
    records, sources, files = defaultdict(list), {}, {}
    for seed in M["SEEDS"]:
        for arm in ("basic", "rel", "shared"):
            x = sources[seed, arm] = load(opts, seed, arm)
            label = f"{arm}-{seed}"
            extra = x.run / "first" if opts.pack else opts.raw / label
            explain(records, x, extra, seed, arm)
            files[label] = extra
    for (seed, version), labels in SCOPES.items():
        root = opts.raw / f"{seed}-{version}"
        files[root.name] = root
        x, t = sources[seed, "shared"], sources[seed, "shared"].tools
        sizes = {r[0]:tuple(map(int, r[1:])) for line in (root / "choices").read_text().splitlines()
                 if (r := line.split())}
        assert sorted(sizes) == sorted(labels)
        for label in labels:
            assert not (root / label / "run.log").read_bytes()
            scope, = t["table"](root / label / "setup.tsv")
            raw = t["table"](root / label / "tasks.tsv")
            assert len(raw) == 480
            if label in ("new-prior", "new"):
                assert R["stable"](raw) == R["stable"](x.arms["full"].values())
            if label in ("old-plain", "old") and (seed == 10193 or version == "earlier"):
                earlier = opts.access / f"pass1-directA-{seed}-rel-confirm" / "tasks.tsv"
                assert R["stable"](raw) == R["stable"](t["table"](earlier))
            rows = {r["task"]:r for r in raw}
            log(records, t, x, rows, scope, seed=seed, training=version, test="scope", mode=label)
            records["members"].append(dict(seed=seed, training=version, mode=label,
                general=sizes[label][0], witness=sizes[label][1], policy=sizes[label][2], names=scope["names"]))
    opts.out.mkdir(exist_ok=True, parents=True)
    for label, rows in records.items():
        M["save"](opts.out / (label + ".tsv"), rows)
    if opts.pack:
        with tarfile.open(opts.pack, "x:xz") as archive:
            for name, folder in files.items():
                for f in sorted(folder.rglob("*")):
                    if not f.is_file() or f.name == "worker.log":
                        continue
                    if f.suffix == ".sexp" and f.name != "model.sexp":
                        continue
                    m = tarfile.TarInfo(name + "/" + f.relative_to(folder).as_posix())
                    m.size = f.stat().st_size
                    with f.open("rb") as src:
                        archive.addfile(m, src)


if __name__ == "__main__":
    p = ArgumentParser(description=__doc__)
    for key in ("earlier", "shared", "raw"):
        p.add_argument(key, type=Path)
    p.add_argument("--out", type=Path)
    p.add_argument("--access", type=Path)
    p.add_argument("--pack", type=Path)
    opts = p.parse_args()
    opts.earlier, opts.shared, opts.raw = (f.resolve() for f in (opts.earlier, opts.shared, opts.raw))
    if opts.out:
        if not opts.access:
            p.error("endpoint check requires --access")
        report(opts)
    else:
        cross(opts)
