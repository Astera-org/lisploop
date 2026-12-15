"""Stress ordinary synthesis, checked round trips and the optional position mechanisms."""

import argparse
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import subprocess

SCRIPT = Path(__file__).with_name("typed-search.lisp").resolve()


def run(root, jobs, budget, out):
    def shard(k):
        cmd = ["sbcl", "--noinform", "--dynamic-space-size", "5500", "--script", str(SCRIPT),
               str(k), "1400", str(jobs), str(budget)]
        return subprocess.run(cmd, cwd=root, stdout=subprocess.PIPE, text=True)
    with ThreadPoolExecutor(max_workers=jobs) as pool:
        parts = list(pool.map(shard, range(jobs)))
    rows = [line for part in parts for line in part.stdout.splitlines()]
    rows.sort(key=lambda line: tuple(map(int, line.split()[:2])))
    with out.open("x") as log:
        print("id transport status work winner", file=log)
        print(*rows, sep="\n", file=log)
    for part in parts:
        part.check_returncode()
    if len(rows) != 2800:
        raise ValueError("Missing typed stress cases")
    status = [Counter(), Counter()]
    for i, line in enumerate(rows):
        idx, mode, verdict, cost, _ = line.split()
        if (int(idx), int(mode)) != divmod(i, 2) or not 0 <= int(cost) <= budget:
            raise ValueError(f"Unexpected result {line}")
        status[int(mode)][verdict] += 1
    print("Cold and experimental arms", status)


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("out", type=Path)
    cli.add_argument("--kernel", type=Path, default=SCRIPT.parents[2] / "v2")
    cli.add_argument("--jobs", type=int, default=8)
    cli.add_argument("--budget", type=int, default=150000)
    args = cli.parse_args()
    run(args.kernel, args.jobs, args.budget, args.out)
