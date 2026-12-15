"""Replay the committed X5 job after a GC failure without touching the supplied run."""
from argparse import ArgumentParser
from pathlib import Path
from types import SimpleNamespace
import json
import runpy
import tarfile
import time
import subprocess
import resource

HERE = Path(__file__).resolve().parent
canonical = runpy.run_path(str(HERE / "check_resume.py"))["canonicalized"]


def compare(opts, digest, path, start, root, mode, kernel):
    event = path / "tail.sexp"
    assert opts.seed == 4057 and opts.transport and opts.split and opts.packed
    assert opts.admission == "witness-first" and opts.acquisition == "roots"
    assert opts.panel == opts.batch == 24 and opts.budget == 5000000 and opts.trial == 1000000
    assert not (opts.nominate_uses or opts.joint or opts.staged or opts.confirm_model)
    cmd = [opts.sbcl, "--dynamic-space-size", str(opts.heap), "--script", HERE / "pressure-replay.lisp",
           path / "state.sexp", digest, event, str(opts.steps-start), mode]
    t0 = time.monotonic()
    with (path / "samples").open("x") as data, (path / "diagnostic").open("x") as log:
        status = subprocess.call(cmd, cwd=kernel, stdout=data, stderr=log)
    used = resource.getrusage(resource.RUSAGE_CHILDREN)
    stats = dict(status=status, cpu=used.ru_utime+used.ru_stime, peak_kib=used.ru_maxrss,
                 elapsed=time.monotonic()-t0, mode=mode, start=start, heap=opts.heap)
    (path / "process.jsonl").write_text(json.dumps(stats)+"\n")
    print(stats, flush=True)
    if status:
        raise SystemExit(status)
    assert not (path / "diagnostic").read_bytes()
    assert canonical(event) == canonical(root / "events.sexp")[start:opts.steps]
    print("All deterministic fields match", flush=True)


def main(a):
    tool = runpy.run_path(str(a.kernel / "gates/x5.py"))
    root = a.kernel / "gates/results/t4057"
    settings = json.loads((root / "manifest.json").read_text())["settings"]
    opts = SimpleNamespace(sbcl="sbcl", heap=a.heap, interval=120, seconds=0, steps=6762,
                           resume=True, **settings)
    path = a.dest.resolve()
    path.mkdir(parents=True)
    (path / "manifest.json").write_bytes((root / "manifest.json").read_bytes())
    if a.boundary:
        state = (root / (a.boundary + ".sexp")).read_bytes()
    else:
        with tarfile.open(a.recovery) as archive:
            state = archive.extractfile("state").read()
    (path / "state.sexp").write_bytes(state)
    end = int(state.splitlines()[-1].split()[3])
    with (root / "events.sexp").open("rb") as source:
        prefix = source.read(end)
    (path / "events.sexp").write_bytes(prefix)
    n = prefix.count(b"\n")
    assert n == 6761 if not a.boundary else n < 6761
    print(f"Replay {n+1}..{opts.steps} with heap {a.heap} MiB", flush=True)
    if a.replay:
        manifest, digest = tool["fingerprint"](opts)
        assert manifest == (path / "manifest.json").read_text()
        tool["verify_checkpoint"](path / "state.sexp")
        return compare(opts, digest, path, n, root, a.replay, a.kernel)
    status = tool["launch"](opts, path)
    if status:
        raise SystemExit(status)
    assert tool["verify_checkpoint"](path / "state.sexp") == (path / "events.sexp").stat().st_size
    trial = canonical(path / "events.sexp")
    assert len(trial) == opts.steps and trial == canonical(root / "events.sexp")[:opts.steps]
    print("All deterministic fields match", flush=True)


if __name__ == "__main__":
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("kernel", type=Path)
    parser.add_argument("dest", type=Path)
    parser.add_argument("--heap", type=int, default=12000)
    parser.add_argument("--replay", choices=["original", "collect"], help="offline paired driver")
    parser.add_argument("--boundary", choices=["h06"])
    parser.add_argument("--recovery", type=Path, default=HERE/"results/replica/t4057-recovery.tar.xz")
    main(parser.parse_args())
