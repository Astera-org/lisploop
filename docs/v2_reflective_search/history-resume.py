"""Reproduce the first work release across the grammar and refutation refactor."""
from argparse import ArgumentParser
from collections import Counter
from hashlib import sha256
import json
from pathlib import Path
import re
import runpy
import subprocess
import sys

D = Path(__file__).resolve().parent
M = runpy.run_path(str(D/"specialized.py"))
R = runpy.run_path(str(D/"check_resume.py"))
T = runpy.run_path(str(D/"production-deploy.py"))
GOAL = 30_000_000_000
PAUSES = {"b71317":139,"g74729":137}


def run(tree,label):
    root = tree/"v2"
    target = Path("gates/results")/label
    assert not (root/target).exists()
    args = [sys.executable,"-I","gates/x5.py","--out",target,"--seed",label[1:],"--heap","36000",
            *M["VARIANTS"][label[0]],"--at-cells",*map(str,M["MARKS"])]
    for limit in (["--steps",str(PAUSES[label])],["--steps","420","--resume"],
                  ["--cells",str(GOAL),"--resume"]):
        subprocess.run([*args,*limit],cwd=root,check=True)


def normalized(tree,label):
    root = tree/"v2"
    path = root/"gates/results"/label
    checkpoint = path/f"c{GOAL}.sexp"
    size = runpy.run_path(str(root/"gates/x5.py"))["verify_checkpoint"](checkpoint)
    manifest = (path/"manifest.json").read_bytes()
    raw = checkpoint.read_bytes().rpartition(b"\n; sha256 ")[0]
    identity = sha256(manifest).hexdigest().encode()
    # The module price is scoped by the same manifest as the agenda.
    # Both positions must contain this exact reference before comparison.
    token = b'#A((64) base-char . "' + identity + b'")'
    assert raw.count(identity)==2
    assert raw.count(b":identity " + token)==raw.count(b":module-price ((" + token)==1
    state = R["TIMES"].sub(b"",raw).replace(identity,b"<source>")
    with (path/"events.sexp").open("rb") as f:
        journal = R["TIMES"].sub(b"",f.read(size))
    return json.loads(manifest),state,journal


def sources(tree,manifest,expected):
    saved = (D/"versions"/expected/"SHA256SUMS").read_bytes()
    assert (tree/"SHA256SUMS").read_bytes()==saved
    refs = {line[66:]:line[:64] for line in saved.decode().splitlines()}
    for path,digest in manifest["sha256"].items():
        assert refs["v2/"+path]==digest==sha256((tree/"v2"/path).read_bytes()).hexdigest()


def check(a,b,label,version):
    (old,u,x),(new,v,y) = (normalized(folder,label) for folder in (a,b))
    assert old["settings"]==new["settings"] and old["sbcl"]==new["sbcl"]
    assert set(old["sha256"])==set(new["sha256"])
    sources(a,old,"syntaxLoop")
    sources(b,new,version)
    for n,(p,q) in enumerate(zip(x.splitlines(),y.splitlines(),strict=True),1):
        if p!=q:
            i=next((j for j in range(min(len(p),len(q))) if p[j]!=q[j]),min(len(p),len(q)))
            raise ValueError(f"{label} step {n} differs at {i}: {p[i:i+80]} {q[i:i+80]}")
    assert x==y and u==v
    lines=x.splitlines()
    counts = Counter(z.decode() for z in re.findall(rb" :job :([a-z-]+) ",x))
    assert len(lines)==sum(counts.values())
    assert b" :job :productions " in lines[PAUSES[label]-1]
    total = int(re.search(rb" :total ([0-9]+) ",lines[-1]).group(1))
    assert total>=GOAL
    return dict(run=label,first=PAUSES[label],second=420,steps=len(lines),total=total,
                solves=counts["solve"],lifts=counts["lift"],syntax=counts["productions"],
                journal=sha256(x).hexdigest(),state=sha256(u).hexdigest())


if __name__=="__main__":
    cli = ArgumentParser(description=__doc__)
    cli.add_argument("revised",type=Path)
    action = cli.add_mutually_exclusive_group(required=True)
    action.add_argument("--resume",choices=PAUSES)
    action.add_argument("--compare",type=Path,help="The original uninterrupted syntaxLoop tree")
    cli.add_argument("--out",type=Path)
    cli.add_argument("--version",choices=("historyReview","namedLiterals"),default="historyReview")
    opts = cli.parse_args()
    if opts.resume:
        run(opts.revised,opts.resume)
    elif opts.out:
        rows = [check(opts.compare,opts.revised,k,opts.version) for k in PAUSES]
        T["write"](opts.out,rows)
    else:
        cli.error("An output file is needed for comparison")

