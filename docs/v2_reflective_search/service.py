"""Apply the same observation method to X5, inside or outside the admitted scope."""
from argparse import ArgumentParser
from concurrent.futures import ThreadPoolExecutor
from itertools import product
from pathlib import Path
import subprocess
import time

HERE = Path(__file__).resolve().parent
STATES = ["b1901", "b2919", "t1901", "t2919"]
MODES = ["deployed", "serving", "direct", "site", "both", "augment"]
HOURS = ("01", "10")


def run(key, hour, mode, a):
    state = key + "-" + hour
    use_export = mode in ("deployed", "serving")
    file = a.export / f"{state}.sexp" if use_export else a.states / key / f"h{hour}.sexp"
    dest = a.out / (state + "-" + mode)
    t0 = time.monotonic()
    cmd = ["sbcl", "--dynamic-space-size", "8000", "--script", HERE / "service.lisp", state,
           file.resolve(), mode, str(a.n)]
    with dest.with_suffix(".tsv").open("x") as out, dest.with_suffix(".err").open("x") as err:
        subprocess.run(cmd, check=True, cwd=a.kernel, stdout=out, stderr=err)
    print(state, mode, round(time.monotonic()-t0, 3), flush=True)


def main(a):
    a.out.mkdir(parents=True, exist_ok=True)
    # Keep the same four independent libraries in each block.
    jobs = product(a.hours, a.modes, a.keys)
    with ThreadPoolExecutor(max_workers=a.jobs) as q:
        list(q.map(lambda item: run(item[2], item[0], item[1], a), jobs))


if __name__ == "__main__":
    parser = ArgumentParser(description=__doc__)
    for k in ("states", "export", "kernel", "out"):
        parser.add_argument(k, type=Path)
    parser.add_argument("--jobs", type=int, default=4)
    parser.add_argument("--keys", nargs="+", choices=STATES, default=STATES)
    parser.add_argument("--modes", nargs="+", choices=MODES + ["scope", "existing"], default=MODES)
    parser.add_argument("--hours", nargs="+", choices=HOURS, default=HOURS)
    parser.add_argument("--n", type=int, default=0, help="Development prefix. Zero means all tasks.")
    main(parser.parse_args())
