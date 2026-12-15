"""Solve with an ordinary learned dictionary. Keep all approaches under the same cell cap."""
from argparse import ArgumentParser
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import runpy
import subprocess

D = Path(__file__).resolve().parent
S = runpy.run_path(str(D / "sketch-experiment.py"))
PANELS, read, write = (S[k] for k in ("PANELS", "read", "write"))
METHODS = "cold passive full single multi select-cold select-passive select-full select-single select-multi".split()


def run(a):
    a.output.mkdir(parents=True)
    def job(spec):
        p, k = spec
        fname = a.output / f"{p}-{k}.tsv"
        print(fname.name, flush=True)
        with fname.open("x") as out:
            subprocess.run(["sbcl", "--dynamic-space-size", "6500", "--script", D / a.script,
                            a.library, a.samples / f"{p}.sexp", str(k), str(a.shards), str(a.budget),
                            *a.methods], cwd=a.tree / "v2", check=True, stdout=out)
    with ThreadPoolExecutor(a.jobs) as workers:
        list(workers.map(job, [(p,k) for k in range(a.shards) for p in PANELS]))


def collect(a):
    rows = {}
    for panel, (_, count, suites) in PANELS.items():
        for k in range(a.shards):
            for r in read(a.output / f"{panel}-{k}.tsv"):
                sig = panel, r['suite'], int(r['id'])
                assert 1 <= sig[2] <= count and sig[1] in suites and (sig[2]-1) % a.shards == k
                assert r['verdict'] != "unverified"
                assert 0 <= int(r["c-paid"]) + int(r["demands"]) <= int(r["work"]) <= a.budget
                assert int(r['paid']) >= int(r["work"]) and not int(r["c-unverified"])
                assert r['method'] in a.methods and (sig, r['method']) not in rows
                if r['winner'] == 'callback':
                    assert int(r['c-held']) > 0
                    if not int(r['width']):
                        assert r["program"] == r["used"] == "none"
                        assert r["verdict"] not in ("sound", "impostor")
                if r['verdict'] == "sound":
                    assert int(r["near"]) == 96 and int(r["far"]) == 96
                rows[sig, r["method"]] = r
    assert len(rows) == sum(n * len(s) for _, n, s in PANELS.values()) * len(a.methods)
    return rows


def main():
    p=ArgumentParser(description=__doc__)
    p.add_argument("output", type=Path)
    for key in ("tree", "samples", "library"):
        p.add_argument("--"+key, type=lambda x: Path(x).resolve())
    p.add_argument("--jobs", type=int, default=4)
    p.add_argument("--shards", type=int, default=2)
    p.add_argument("--budget", type=int, default=5_000_000)
    p.add_argument("--methods", nargs="+", default=METHODS)
    p.add_argument("--script", default="lift-service.lisp")
    a=p.parse_args()
    if a.tree:
        assert a.samples and a.library
        run(a)
    collect(a)


if __name__ == "__main__":
    main()
