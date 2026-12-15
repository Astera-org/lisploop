"""Run the step 4b stop rule on private copies of the same Lisp tree.

The projected arm returns the already computed preimage and forwards it
to the element bank. No additional operator or task filters. Rebuild
using make -C v2 tasks x7-tasks if the local fixtures are absent.
"""
import argparse
import pathlib
import shutil
import subprocess
import tempfile

HERE = pathlib.Path(__file__).resolve().parent
SRC = HERE.parents[1] / "v2"


def replace_once(text, needle, new):
    if text.count(needle) != 1:
        raise ValueError(f"expected one instance of {needle!r}")
    return text.replace(needle, new)


def extend(scratch):
    synth = scratch / "synth.lisp"
    s = synth.read_text()
    edits = [
        ("(if (nth-value 1 (unary-pullback-target-mask op target counts)) :defer :ok)",
         "(multiple-value-bind (m e) (unary-pullback-target-mask op target counts) (values (if e :defer :ok) m))"),
        ("(ways 1) preimage-deferred)", "(ways 1) preimage-deferred masks)"),
        ("(make-array (space-n positions) :initial-element full-i)",
         "(position-targets masks count-column (space-n positions) full-i)"),
        ("for st = (aggregate-preimage-status name type counts target)",
         "for (st masks) = (multiple-value-list (aggregate-preimage-status name type counts target))"),
        ("unnest (eq st :defer)", "unnest (eq st :defer) masks"),
        ("(name leaf counts unnest defer-p) spec", "(name leaf counts unnest defer-p masks) spec"),
        ("(max 1 (length agg-specs)) defer-p", "(max 1 (length agg-specs)) defer-p masks"),
    ]
    for pair in edits:
        s = replace_once(s, *pair)
    synth.write_text(s)
    with (scratch / "wake.lisp").open("a") as f:
        f.write("\n" + (HERE / "projection.lisp").read_text())


def measure(args, scratch):
    gates = scratch / "gates"
    local = gates / "results"
    local.mkdir(parents=True)
    (local / "tasks").symlink_to(SRC / "gates/results/tasks", target_is_directory=True)
    for path in SRC.glob("*.lisp"):
        shutil.copyfile(path, scratch / path.name)
    for name in ("x4.lisp", "common.lisp", "ladder.lisp", "library.sexp"):
        shutil.copyfile(SRC / "gates" / name, gates / name)
    runner = gates / "x4.lisp"
    script = runner.read_text()
    if args.suite == "lifted":
        script = replace_once(script, "tasks/battery.sexp", "tasks/x7-lifted.sexp")
        script = replace_once(script, "(oddp (incf k))", "t")
        script = replace_once(script, ":operators (getf form :operators)", ":operators 0")
    if args.arm == "projected":
        extend(scratch)
        script += '\n(format t "Requests, positions, restricted, setup cells ~s~%" *mask-counts*)\n'
    runner.write_text(script)
    arm = args.arm if args.arm != "projected" else "wake"
    limit = str(args.limit or 99999)
    budget = "15000000" if args.suite == "lifted" else "50000000"
    args.out.mkdir(parents=True, exist_ok=True)
    prefix = args.out / f"{args.suite}-{args.arm}"
    with prefix.with_suffix(".log").open("w") as f:
        subprocess.run(["sbcl", "--noinform", "--dynamic-space-size", "7000",
                        "--script", str(runner), arm, limit, budget],
                       cwd=scratch, check=True, stdout=f, stderr=subprocess.STDOUT)
    shutil.copyfile(local / f"x4-{arm}.txt", prefix.with_suffix(".txt"))


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("suite", choices=("x4", "lifted"))
    parser.add_argument("arm", choices=("early", "wake", "projected", "plain", "types", "tentative"))
    parser.add_argument("--out", type=pathlib.Path, default=HERE / "results")
    parser.add_argument("--limit", type=int)
    parser.add_argument("--kernel", type=pathlib.Path, default=SRC)
    arguments = parser.parse_args()
    SRC = arguments.kernel.resolve()
    with tempfile.TemporaryDirectory() as tmp:
        measure(arguments, pathlib.Path(tmp))

