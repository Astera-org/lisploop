"""Verify a saved conditional-question study, optionally regenerating its raw data.

WORK is an empty location. FUNCTIONS is the restored X5 functions tree
with its h02 checkpoints. With --service also repeat synthesis and the
initial judging, comparing deterministic fields with every saved row.
"""
from argparse import ArgumentParser
from pathlib import Path
import runpy
from subprocess import run
from sys import executable

D = Path(__file__).resolve().parent
R = D / "results"
H = runpy.run_path(str(D / "hourly.py"))
CONFIGS = {"cost": "answerPrice", "dependent": "dependent",
           "continued": "answerTail", "computed": "computedTail"}


def python(name, *args):
    run([executable, "-I", D / (name + ".py"), *args], check=True)


def lisp(kernel, output, script, *args):
    with output.open("x") as f:
        run(["sbcl", "--script", D / (script + ".lisp"), *args], stdout=f, cwd=kernel, check=True)


def same(a, b):
    def digests(folder):
        return {x.relative_to(folder): H["digest"](x) for x in folder.rglob("*") if x.is_file()}
    left, right = digests(a), digests(b)
    assert left and left == right, (a, b, set(left.items()) ^ set(right.items()))
    print("Matched", b, flush=True)


def finite(work, ref, engines, base):
    for tag, engine, extended in (("small", "dependent", False), ("continued", "continued", False),
                                  ("moreCalls", "continued", True), ("moreOps", "computed", True)):
        k = engines[engine]
        d = work / tag
        d.mkdir()
        details = work / ("tables" if tag == "small" else tag + "-tables")
        lisp(k, d / "chains.tsv", "dependent-check" if tag == "small" else "continued-check")
        lisp(k, d / "questions.tsv", "dependent-minima", d / "grammar.tsv", *(["extended"] if extended else []))
        same(d, ref / tag)
        extra = ["--source", base] if tag == "small" else (["--extended"] if extended else [])
        python("conditional-report", d, details, *extra)
        same(details, ref / details.name)
    lisp(engines["cost"], work / "old.tsv", "required-check")
    assert (work / "old.tsv").read_bytes() == (base / "cost/coverage.tsv").read_bytes()


def service(work, base, reserved, engines, releases, jobs):
    for tag in CONFIGS:
        k = engines[tag]
        log = work / "repeat" / tag
        methods = {"cost": [], "dependent": ["--methods", "first", "dependent"]}.get(
            tag, ["--methods", "dependent"])
        for dataset, series in (("latent", ["first", "second"]), ("required", ["third"])):
            python("required-run", k, R / dataset, log / "raw", "--jobs", jobs, "--series", *series,
                   "--reference", base / tag / "raw", *methods)
        python("required-held", k, releases, R / "lift-releases/current/standard", log / "held",
               "--jobs", jobs, "--reference", base / tag / "held", *methods)
    python("required-run", engines["continued"], work / "teachers", work / "repeat/reserved",
           "--jobs", jobs, "--series", "fourth", "fifth", "--methods", "first", "dependent",
           "--reference", reserved / "continued/raw")


def main(o):
    ref, w = o.saved, o.work
    w.mkdir(parents=True)
    releases = o.functions / "v2/gates/results"
    replica = releases / "tasks/x5"
    engines = {}
    for label, pin in CONFIGS.items():
        path = w / "kernels" / pin
        python("versions", "restore", pin, path, "--replica", replica)
        engines[label] = path / "v2"
    base = w / "service"
    reserved = w / "reserved"
    H["extract"](ref / "service.tar.xz", base)
    H["extract"](ref / "new-service.tar.xz", reserved)
    finite(w, ref, engines, base)
    python("continuation-data", engines["continued"], w / "teachers")
    same(w / "teachers", ref / "teachers")
    fits = base / "dependent/raw/second/short/dependent"
    lisp(engines["dependent"], w / "scan-answers.txt", "scan-answers",
         fits / "entries.sexp", fits / "answers.sexp")
    assert (w / "scan-answers.txt").read_bytes() == (ref / "scan-answers.txt").read_bytes()
    python("continuation-stress", engines["computed"], base, w / "stress",
           "--releases", releases, "--data", replica, "--jobs", o.jobs)
    same(w / "stress", ref / "stress")
    python("continuation-stress", engines["continued"], reserved, w / "new-stress",
           "--new", w / "teachers", "--jobs", o.jobs)
    same(w / "new-stress", ref / "new-stress")
    if o.service:
        service(w, base, reserved, engines, releases, o.jobs)


if __name__ == "__main__":
    cli = ArgumentParser(description=__doc__)
    cli.add_argument("work", type=Path)
    cli.add_argument("functions", type=Path)
    cli.add_argument("--saved", type=Path, default=R / "dependent")
    cli.add_argument("--jobs", default="2")
    cli.add_argument("--service", action="store_true")
    opts = cli.parse_args()
    for field in ("saved", "work", "functions"):
        setattr(opts, field, getattr(opts, field).resolve())
    main(opts)

