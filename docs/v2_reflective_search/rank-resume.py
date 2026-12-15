"""Verify the retry model across a process boundary."""
from argparse import ArgumentParser
from pathlib import Path
from types import SimpleNamespace
import json
import runpy

HERE = Path(__file__).resolve().parent
X = runpy.run_path(str(HERE / "x5-reports.py"))
CHECK = runpy.run_path(str(HERE / "check_resume.py"))


def verify(kernel, dest):
    tools = runpy.run_path(str(kernel / "gates/x5.py"))
    results = kernel / "gates/results"
    one, two = (results / x for x in ("one", "two"))
    raw = (one / "manifest.json").read_text()
    args = json.loads(raw)["settings"]
    expected, code = tools["fingerprint"](SimpleNamespace(sbcl="sbcl", **args))
    assert raw == expected and args["rank_retries"] and args["seed"] == 20477
    for run, schedule in ((one, [490]), (two, [370, 490])):
        receipts = [json.loads(r) for r in (run/"process.jsonl").read_text().splitlines()]
        assert [r["steps"] for r in receipts] == schedule
        assert all(not r["status"] and r["resume"] == (i > 0) for i, r in enumerate(receipts))
        end = tools["verify_checkpoint"](run / "state.sexp")
        assert (run / "events.sexp").stat().st_size == end
        assert code.encode() in (run / "state.sexp").read_bytes()[:150]
        assert len((run / "events.sexp").read_bytes().splitlines()) == 490
    CHECK["check"](one, two)
    partial = two/"partial.sexp"
    prefix = tools["verify_checkpoint"](partial)
    assert len((two/"events.sexp").read_bytes()[:prefix].splitlines()) == 370
    state = partial.read_bytes()
    assert b" :steps 370 " in state and b"#S(retry-partition " in state and code.encode() in state[:150]
    if dest:
        dest.mkdir(parents=True, exist_ok=True)
        X["pack"](one, dest/"one.tar.xz", ["state"], training_only=True)
        X["pack"](two, dest/"two.tar.xz", ["partial", "state"], training_only=True)
    print("Prior model present at step 370, resumed through 490")


if __name__ == "__main__":
    p = ArgumentParser(description=__doc__)
    p.add_argument("kernel", type=Path)
    p.add_argument("--pack", type=Path)
    o = p.parse_args()
    verify(o.kernel, o.pack)
