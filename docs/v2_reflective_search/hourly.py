"""Assemble or independently regenerate the tables for an entire X5 study.

Use a fresh restored tree with --read to avoid any overlap with a running
experiment. The input archives hold raw results. All tables are rederived
from those results, including omissions, guidance, costs, and confidence
intervals. Do not mix restored and newly trained runs.
"""
from argparse import ArgumentParser
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha256
from pathlib import Path
import runpy
import subprocess
import sys
import tarfile

HERE = Path(__file__).resolve().parent
CONFIG = runpy.run_path(str(HERE / "replica.py"))


def extract(file, dst):
    dst.mkdir(parents=True)
    with tarfile.open(file, "r:xz") as archive:
        if not all(entry.isfile() for entry in archive):
            raise ValueError(f"Unexpected archive member in {file}")
        archive.extractall(dst, filter="data")


def digest(file):
    return sha256(file.read_bytes()).hexdigest()


def build(o):
    cross = o.study == "cross"
    arms, seeds = (("ptru", CONFIG["CROSS_SEEDS"]) if cross else ("bcsptq", CONFIG["SEEDS"]))
    contrasts = ("t/u", "p/r", "p/t", "r/u") if cross else ("b/p", "c/p", "s/p", "p/t", "t/q")
    observed = o.study == "observed"
    admission = o.study == "admission"
    consequence = o.study == "consequence"
    paired = o.study == "outside"
    specialized = o.study == "specialized" or paired
    integrated = o.study == "integrated" or admission or consequence or specialized
    combined = observed or integrated
    if integrated:
        design = "specialized" if paired else o.study
        experiment = runpy.run_path(str(HERE / ("admission-run.py" if admission else design+".py")))
        arms, seeds = experiment["VARIANTS"], experiment["SEEDS"]
        contrasts = ("g/b","g/p","g/a","p/b","a/b") if admission else ("n/f", "n/o", "n/l", "o/f", "l/f")
        if consequence:
            contrasts = ("d/b", "d/r", "d/c", "c/b", "r/b")
        if specialized:
            contrasts = ("s/b", "s/d", "s/g", "d/b", "g/b")
        if paired:
            arms, contrasts = "sb", ("s/b",)
    if observed:
        experiment = runpy.run_path(str(HERE / "observed.py"))
        arms, seeds, contrasts = experiment["VARIANTS"], experiment["SEEDS"], ("t/i",)
    names = [f"{a}{n}" for a in arms for n in seeds]
    kernel = o.tree / "v2"
    runs = kernel / "gates/results"
    dest = o.out
    dest.mkdir(parents=True)
    expected = {}
    source = o.read
    evidence = source or o.evidence or dest
    if source:
        for line in (source / "SHA256SUMS").read_text().splitlines():
            checksum, path = line.split("  ")
            if Path(path).is_absolute() or ".." in Path(path).parts or path in expected:
                raise ValueError(f"Invalid path {path}")
            expected[path] = checksum
        if not expected or any(digest(source / k) != h for k, h in expected.items()):
            raise ValueError("Changed study archive or table")

    def call(script, *args, output=None):
        subprocess.run([sys.executable, "-I", HERE / (script+".py"), *args], check=True,
                       cwd=kernel, stdout=output)

    def per_run(name):
        run = runs / name
        raw = name + ".tar.xz"
        extra = name + "-guidance.tar.xz"
        if source:
            if raw not in expected or (not combined and extra not in expected):
                raise ValueError(f"Missing archives for {name}")
            extract(source / raw, run)
            if not combined:
                extract(source / extra, run / "guidance")
        flags = ["--integrated"] if integrated else (["--"+o.study] if combined or cross else [])
        if specialized:
            flags.append("--specialized")
        call("x5-reports", run, dest / name, "--kernel", kernel, *flags,
             *(["--pack", dest / raw] if o.pack else []))
        # Later studies record intermediate controls with the main score.
        if not combined:
            call("guidance", run, run / "guidance", dest / (name+"-guidance"), "--kernel", kernel,
                 *(["--pack", dest / extra] if o.pack else []))

    with ThreadPoolExecutor(max_workers=o.jobs) as pool:
        list(pool.map(per_run, names))
    call("returns", kernel, dest / "returns", *names, "--evidence", evidence, "--contrasts", *contrasts)
    call("return-slices", dest / "returns")
    stream = ["--stream", "1920"] if specialized else []
    call("visits", dest / "returns" / "visits.tsv", *(runs / n for n in names), *stream)
    call("forecast", dest / "returns" / "forecast", *(runs / n for n in names), *stream)
    with (dest / "campaigns.tsv").open("w") as f:
        call("campaigns", *(runs / n for n in names), output=f)
    if specialized:
        call("specialized-report", kernel, dest / "syntax", "--evidence", evidence,
             *(["--paired"] if paired else []))
    elif consequence:
        call("consequence-report", kernel, dest / "consequences", "--evidence", evidence)
    elif integrated:
        call("integrated-report", kernel, dest / "functions", "--evidence", evidence,
             *(["--admission"] if admission else []))
    else:
        call("opportunity", o.tree, dest / "recipes", *(runs / n for n in names))
    if cross:
        call("cross-report", kernel, dest / "crossed", "--evidence", evidence)
    if observed:
        call("observed-report", kernel, dest / "observation", "--evidence", evidence)
    files = {p.relative_to(dest).as_posix(): digest(p) for p in sorted(dest.rglob("*")) if p.is_file()}
    if source:
        tables = {k: h for k, h in expected.items() if not k.endswith(".tar.xz")}
        if files != tables:
            diff = [k for k in sorted(set(files) | set(tables)) if files.get(k) != tables.get(k)]
            raise ValueError(f"Different regenerated reports {diff}")
        print(f"{len(files)} tables match the published {o.study} run.")
    else:
        if o.pack:
            for file in sorted(evidence.glob("*-recovery*.tar.xz")):
                if file.name.split("-")[0] in names:
                    files[file.name] = digest(file)
                    if file.resolve() != (dest / file.name).resolve():
                        (dest / file.name).write_bytes(file.read_bytes())
        (dest / "SHA256SUMS").write_text("".join(f"{h}  {p}\n" for p, h in sorted(files.items())))


if __name__ == "__main__":
    p = ArgumentParser(description=__doc__)
    p.add_argument("study", choices=("replica", "cross", "observed", "integrated", "admission", "consequence", "specialized", "outside"))
    p.add_argument("tree", type=Path, help="restored source tree containing v2")
    p.add_argument("out", type=Path, help="new directory for tables")
    p.add_argument("--jobs", type=int, default=1)
    p.add_argument("--evidence", type=Path, help="directory containing any recovery archives for a new study")
    mode = p.add_mutually_exclusive_group()
    mode.add_argument("--read", type=Path, help="extract and verify a published archive")
    mode.add_argument("--pack", action="store_true", help="include raw measurements with tables")
    args = p.parse_args()
    if args.jobs <= 0 or (args.read and args.evidence):
        p.error("Use a positive job count and supply recovery evidence only for new results")
    for field in ("tree", "out", "read", "evidence"):
        path = getattr(args, field)
        if path is not None:
            setattr(args, field, path.resolve())
    build(args)
