"""Check all population signatures and replay the independent generator in Lisp."""
import argparse
from collections import Counter
from hashlib import sha256
import json
from pathlib import Path
import subprocess
import tempfile

D=Path(__file__).resolve().parent


def check(source,tree,validation_only=False):
    files={name:sha for sha,name in (s.split() for s in (source/"SHA256SUMS").read_text().splitlines())}
    assert set(files)=={"index.json","shift.sexp","transfer.sexp","stream.sexp","validation.sexp",
                        "retention.sexp","catalog.sexp"}
    for f,h in files.items():
        if validation_only and f not in {"index.json","validation.sexp"}:
            continue
        assert sha256((source/f).read_bytes()).hexdigest()==h
    index=json.loads((source/"index.json").read_text())
    if validation_only:
        index={k:v for k,v in index.items() if k.startswith("validation-")}
    samples=[r for k,r in index.items() if not k.startswith("shift-")]
    assert len(samples)==len({r["signature"] for r in samples})==(192 if validation_only else 2320)
    assert len(set(r["expression"] for r in samples))==len(samples)
    assert sum(r["nested"] for r in samples)==(0 if validation_only else 32)
    for name,r in index.items():
        if name.startswith("shift-"):
            assert index["transfer-"+name[6:]]==r
    for split,n in (("stream",2000),("validation",192),("transfer",128),("shift",128)):
        if validation_only and split!="validation":
            continue
        counts=Counter(v["root"] for k,v in index.items() if k.startswith(split+"-"))
        assert counts=={kind:n//4 for kind in ("fold","scan","tabulate","where")}
    with tempfile.TemporaryDirectory() as tmp:
        p=Path(tmp)/"recipes.sexp"
        p.write_text("".join(f'({k} {v["expression"]})\n' for k,v in sorted(index.items())))
        subprocess.run(["sbcl","--dynamic-space-size","6500","--script",D/"functions-check.lisp",
                        str(source.resolve())+"/",p,*(["validation"] if validation_only else [])],cwd=tree/"v2",check=True)


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("source",type=Path)
    p.add_argument("tree",type=Path)
    p.add_argument("--validation-only",action="store_true",help="Verify a draw without reading test data")
    check(**vars(p.parse_args()))
