"""Run the original X4 and public drivers in isolated copies of tree13."""
from argparse import ArgumentParser
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from shutil import copytree
import subprocess

HERE = Path(__file__).resolve().parent
ARMS = {"flat": ("nil", 64), "one": ("t", 64), "nested": (3, 64), "wide": ("t", 256), "deep": (3, 256)}


def run(folder, name, mode, jobs):
    flag, quota = ARMS[name]
    kernel = folder / name / "v2"
    command = ["sbcl", "--noinform", "--dynamic-space-size", "12000", "--script"]
    public = mode == "public"
    if public:
        command.extend(["gates/public.lisp", f"jobs={jobs}",
                        f"with=(setf *guarded-projections* {flag} *separator-budget* {quota})"])
    else:
        command.extend([HERE / "tree-x4.lisp", str(flag), str(quota), mode])
    with (folder / (name + "-" + mode + ".log")).open("xb") as log:
        rc = subprocess.run(command, cwd=kernel, stdout=log, stderr=subprocess.STDOUT).returncode
    if rc and (not public or rc != 1 or "GATE public 1darc:" not in Path(log.name).read_text()):
        raise RuntimeError((name, mode, rc))
    print(name, mode, "exit", rc, flush=True)


if __name__ == "__main__":
    cli = ArgumentParser(description=__doc__)
    cli.add_argument("tree", type=Path)
    cli.add_argument("folder", type=Path)
    cli.add_argument("--jobs", type=int, default=2, help="Workers per simultaneous public run")
    cli.add_argument("--parallel", type=int, default=5, help="Independent arms per driver")
    args = cli.parse_args()
    out = args.folder.resolve()
    out.mkdir(parents=True)
    for name in ARMS:
        copytree(args.tree / "v2", out / name / "v2")
    with ThreadPoolExecutor(max_workers=args.parallel*3) as pool:
        jobs = [pool.submit(run, out, name, mode, args.jobs)
                for name in ARMS for mode in ("public", "early", "wake")]
        for job in jobs:
            job.result()
