"""Check the eight abandoned starts and replay one training job on each kernel.

Nothing here scores a model. The two historical states used for diagnosis
are read under the OLD identity in throwaway directories. These experiments
never become training prefixes or release inputs for the new kernel.
"""
import argparse
import csv
from hashlib import sha256
import json
from pathlib import Path
import runpy
import shutil
import subprocess
import sys
import tarfile
from tempfile import TemporaryDirectory
from types import SimpleNamespace

HERE = Path(__file__).resolve().parent
EXP = runpy.run_path(str(HERE / "integrated.py"))
READ = runpy.run_path(str(HERE / "pilot.py"))
BAD = "o36913"


def inspect(tool, base, tag, seed, files):
    run = base / f"{tag}{seed}"
    manifest = (run / "manifest.json").read_text()
    cfg = json.loads(manifest)["settings"]
    assert cfg["seed"] == seed and cfg["admission"] == "general-first"
    assert cfg["open_calls"] == (tag in "of") and cfg["infer_callbacks"] == (tag in "lf")
    assert cfg["select_inputs"] and cfg["packed"] and cfg["transport"] and cfg["split"]
    expected, identity = tool["fingerprint"](SimpleNamespace(sbcl="sbcl", **cfg))
    assert manifest == expected
    saved = READ["checkpoint"](tool, run, "state", identity)
    assert saved[-1] < 30_000_000_000
    assert not (run / "score").exists() and not any(run.glob("[ch][0-9]*.sexp"))
    files.extend(run / f for f in ("events.sexp", "manifest.json", "state.sexp"))
    log = run.with_suffix(".log")
    files.append(log)
    cause = "stopped"
    if run.name == BAD:
        data = log.read_text()
        assert "Unhandled search-defect" in data and "(disc00156 (lambda" in data and ":STEPS 1204 " in data
        assert saved[0] == 989
        receipt = run / "process.jsonl"
        assert json.loads(receipt.read_text())["status"] == 1
        files.append(receipt)
        cause = "refused"
    return run.name, *saved, cause


def launch(kernel, folder, identity, steps):
    params = (36913, 24, 24, 5_000_000, 1_000_000, 1, 1, 0, 0, 0, 1, 3, 1, 0, 0, 0, 0, 1, 1, 0)
    cmd = ["sbcl", "--noinform", "--dynamic-space-size", "12000", "--script", "gates/x5.lisp",
           str(folder.resolve()) + "/", identity, *map(str, params), "0", str(steps), "120", "1", "0"]
    return subprocess.run(cmd, cwd=kernel, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)


def replay(old, new, dst):
    train = runpy.run_path(str(old / "gates/x5.py"))
    cfg = json.loads((old / "gates/results" / BAD / "manifest.json").read_text())
    _, identity = train["fingerprint"](SimpleNamespace(sbcl="sbcl", **cfg["settings"]))
    altered = {n for n, v in cfg["sha256"].items() if sha256((new / n).read_bytes()).hexdigest() != v}
    assert altered == {"synth.lisp"}, altered
    with TemporaryDirectory() as tmp:
        head = Path(tmp) / "old"
        patched = Path(tmp) / "patched"
        shutil.copytree(old / "gates/results" / BAD, head)
        advance = launch(old, head, identity, 1204)
        if advance.returncode:
            sys.exit(advance.stdout[-1500:])
        start = READ["checkpoint"](train, head, "state", identity)
        assert start[0] == 1204 and start[-1] == 9384292184
        shutil.copytree(head, patched)
        fail = launch(old, head, identity, 1205)
        assert fail.returncode and "Unhandled search-defect" in fail.stdout
        message, = [line.split("root: DEFECT: ")[1] for line in fail.stdout.splitlines()
                    if line.startswith("Unhandled search-defect")]
        assert "disc00156" in message and "disc00243" in message and "requirement" in message
        safe = launch(new, patched, identity, 1205)
        if safe.returncode:
            sys.exit(safe.stdout[-1500:])
        end = READ["checkpoint"](train, patched, "state", identity)
        event = (patched / "events.sexp").read_text().splitlines()[-1]
        assert end[0] == 1205 and ":payload (1180 0 :choose)" in event
        assert ":status :unsolved :learned nil" in event
        with dst.open("w") as out:
            print("prefix", start[0], start[-1], file=out)
            print("original refused", message, file=out)
            print("repaired unsolved", end[0], end[-1], end[-1]-start[-1], file=out)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("old", type=Path, help="Restored integratedScore v2 directory with pilot files")
    p.add_argument("new", type=Path, help="Restored quotientCalls v2 directory")
    p.add_argument("output", type=Path, help="Fresh folder for the two small reports")
    p.add_argument("--pack", type=Path)
    o = p.parse_args()
    o.output.mkdir(parents=True)
    base = o.old / "gates/results"
    tool = runpy.run_path(str(o.old / "gates/x5.py"))
    files = []
    rows = [inspect(tool, base, tag, seed, files)
            for tag in EXP["VARIANTS"] for seed in EXP["SEEDS"]]
    with (o.output / "stopped.tsv").open("w") as out:
        w = csv.writer(out, delimiter="\t", lineterminator="\n")
        w.writerow(["run", "jobs", "wall", "cpu", "paid", "reason"])
        w.writerows(rows)
    if o.pack:
        with tarfile.open(o.pack, "x:xz") as archive:
            for path in sorted(files):
                info = tarfile.TarInfo(path.relative_to(base).as_posix())
                info.size = path.stat().st_size
                with path.open("rb") as f:
                    archive.addfile(info, f)
    replay(o.old, o.new, o.output / "replay.txt")


if __name__ == "__main__":
    main()
