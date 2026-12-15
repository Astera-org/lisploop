"""Generate independent calibration trials on a split of the X7 demonstrations."""
import argparse
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import runpy
import subprocess
import time


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("out", type=Path)
    cli.add_argument("--kernel", type=Path, default=Path(__file__).resolve().parents[2] / "v2")
    cli.add_argument("--jobs", type=int, default=8)
    cli.add_argument("--stage", choices=["all", "trials", "fit", "evaluate", "analyze"], default="all")
    opts = cli.parse_args()
    n = opts.jobs
    d = opts.out.resolve()
    d.mkdir(parents=True, exist_ok=opts.stage not in {"all", "trials"})
    script = Path(__file__).with_name("context-trials.lisp").resolve()
    command = ["sbcl", "--noinform", "--dynamic-space-size", "7500",
               "--script", str(script), "load-only", f"snapshot={d}/training.sexp",
               f"model={d}/model.sexp"]
    start = time.monotonic()

    def run(i):
        args = ["fit"] if i == "fit" else ["trials", f"shard={i}", f"n={n}", f"out={d}/{i}.sexp"]
        with (d / f"{i}.log").open("x") as log:
            subprocess.run(command + args, cwd=opts.kernel, check=True, stdout=log, stderr=subprocess.STDOUT)
    if opts.stage in {"trials", "all"}:
        run("fit")
        with ThreadPoolExecutor(max_workers=n) as pool:
            list(pool.map(run, range(n)))
        rows = sorted(x for i in range(n) for x in (d / f"{i}.sexp").read_text().splitlines())
        assert len(rows) == 1367
        (d / "trials.sexp").write_text("\n".join(rows) + "\n")
        print(f"{len(rows)} pairs. {time.monotonic()-start:.3f} seconds, {n} workers.")
    command[5] = str(script.with_name("context-fit.lisp"))

    def estimate(i):
        args = ["estimate", f"fold={i}", f"trials-file={d}/trials.sexp", f"out={d}/{i}.gate"]
        with (d / f"{i}.fit.log").open("x") as log:
            subprocess.run(command + args, cwd=opts.kernel, check=True, stdout=log, stderr=subprocess.STDOUT)

    def evaluate(i):
        args = ["evaluate", f"shard={i}", f"n={n}", f"models={d}", f"out={d}/{i}.tsv"]
        with (d / f"{i}.eval.log").open("x") as log:
            subprocess.run(command + args, cwd=opts.kernel, check=True, stdout=log, stderr=subprocess.STDOUT)

    if opts.stage in {"fit", "all"}:
        with ThreadPoolExecutor(max_workers=n) as pool:
            list(pool.map(estimate, range(6)))
    if opts.stage in {"evaluate", "all"}:
        with ThreadPoolExecutor(max_workers=n) as pool:
            list(pool.map(evaluate, range(n)))
    if opts.stage in {"analyze", "evaluate", "all"}:
        for i in range(6):
            print((d / f"{i}.gate").read_text().strip())
        runpy.run_path(str(script.with_name("support.py")))["summarize"](d)
    print(f"{opts.stage} elapsed {time.monotonic()-start:.3f}s")


if __name__ == "__main__":
    main()
