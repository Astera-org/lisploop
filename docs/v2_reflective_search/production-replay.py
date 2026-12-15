"""Rebuild the grammar service comparisons. Optionally rerun from frozen releases.

The fast path takes only the archived evidence. --functions expects a restored
quotientCalls tree with the eight function learners' complete journal prefixes
and h01 and h08 checkpoints. All new files go into a fresh output directory.
"""
from argparse import ArgumentParser
from pathlib import Path
import runpy
import subprocess
import sys
import tarfile


D = Path(__file__).resolve().parent
RECORD = D/"results/grammar-service"
PINS = {"syntax":"boundedSyntax", "correct":"boundedGrammar", "prepared":"preparedGraph",
        "old":"grammarDev", "parent":"answerTail"}


def call(script,*args):
    subprocess.run([sys.executable,"-I",D/(script+".py"),*map(str,args)],check=True)


def check_tables(path, keys=None):
    target = RECORD/path.relative_to(ROOT)
    files = keys or [p.name for p in target.glob("*.tsv")]
    assert files
    for key in files:
        assert (path/key).read_bytes()==(target/key).read_bytes(), path/key


def finite(out, pins):
    out.mkdir()
    for case in ("syntax","correct","prepared"):
        params = ["prepared"] if case=="prepared" else []
        proc = subprocess.run(["sbcl","--dynamic-space-size","4500","--script",
                               D/"production-minima.lisp",*params],cwd=pins[case]/"v2",
                              capture_output=True,text=True)
        if case=="syntax":
            # The earlier version should double-count the closed lambda.
            assert proc.returncode and "Expected 24 ways at 4, received fit 32" in proc.stdout
            lines = [s for s in proc.stdout.splitlines() if s.startswith("Expected ")]
            assert len(lines)==1
            (out/"before.txt").write_text(lines[0]+"\n")
            assert (out/"before.txt").read_bytes()==(RECORD/"finite/before.txt").read_bytes()
        else:
            proc.check_returncode()
            (out/(case+".tsv")).write_text(proc.stdout)
    check_tables(out)


def redo(root, functions, jobs):
    subprocess.run(["sha256sum","-c","--quiet","SHA256SUMS"],cwd=RECORD,check=True)
    ref = root/"record"
    ref.mkdir(parents=True)
    with tarfile.open(RECORD/"observations.tar.xz") as bundle:
        assert all(m.isfile() for m in bundle)
        bundle.extractall(ref,filter="data")
    if functions:
        pins = {k:root/"sources"/v for k,v in PINS.items()}
        for case,tag in PINS.items():
            call("versions","restore",tag,pins[case],"--replica",functions/"v2/gates/results/tasks/x5")
        finite(root/"finite",pins)
    def raw(case):
        return (root if functions else ref)/case/"raw"
    def launch(case):
        return ["--kernel",pins[case],"--functions",functions] if functions else []
    for tag in ("syntax","correct","prepared"):
        folder = root/tag
        args = [raw(tag),folder/"tables"]
        if tag=="prepared":
            args += [raw("correct")]
        elif functions:
            args += ["--parent",pins["parent"]]
        if functions:
            args += ["--reference",ref/tag/"raw"]
        call("prepared-deploy" if tag=="prepared" else "production-deploy",
             *args,*launch(tag),"--jobs",jobs)
        check_tables(folder/"tables")
        arms = ["--arms","off","early","prefix","types","prepared"] if tag=="prepared" else []
        record = [] if functions else ["--record",ref/tag/"stress"]
        call("production-stress",pins[tag] if functions else ref,functions or ref,raw(tag),
             folder/"stress","--jobs",jobs,*arms,*record)
        check_tables(folder/"stress")
        if functions:
            for f in (ref/tag/"stress").glob("*.tsv"):
                assert f.read_bytes()==(folder/"stress"/f.name).read_bytes()
        print("Verified",tag,flush=True)

    fees = root/"fees"
    fees.mkdir()
    call("production-limit",raw("old"),fees/"impact.tsv","--after",raw("syntax"),*launch("old"),
         *(["--reference",ref/"old/raw"] if functions else []))
    check_tables(fees)
    call("production-trials",raw("trials"),root/"trials","--measurement",root/"prepared",
         *launch("prepared"),*(["--reference",ref/"trials/raw"] if functions else []),"--jobs",jobs)
    check_tables(root/"trials")
    call("production-origin",(root if functions else ref)/"prepared",root/"origins","--jobs",jobs,
         *launch("prepared"),*([] if functions else ["--record",ref/"origins"]))
    check_tables(root/"origins")
    if functions:
        for f in (ref/"origins").glob("*.tsv"):
            assert f.read_bytes()==(root/"origins"/f.name).read_bytes()
    print("Verified the shared cap, decisions and source coverage",flush=True)


if __name__=="__main__":
    p = ArgumentParser(description=__doc__)
    p.add_argument("directory",type=lambda s:Path(s).resolve())
    p.add_argument("--functions",type=lambda s:Path(s).resolve())
    p.add_argument("--jobs",type=int,default=2)
    opts = p.parse_args()
    ROOT = opts.directory
    redo(ROOT,opts.functions,opts.jobs)

