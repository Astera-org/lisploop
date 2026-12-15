"""Repeat the complete real-grammar comparison and verify the finite one."""
import argparse
import csv
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha256
from pathlib import Path
import runpy
import subprocess
D=Path(__file__).resolve().parent
G=runpy.run_path(str(D/"type-context.py"))
VERSIONS=("namedLiterals","typeOutside")


def launch(tree,label,args):
    return subprocess.check_output(["sbcl","--dynamic-space-size","6000","--script",str(D/label),*args],
                                   cwd=tree/"v2")


def finite(trees):
    baseline,after=[launch(t,"type-law.lisp",[]) for t in trees]
    assert baseline==after and len(baseline.splitlines())==4096
    return sha256(baseline).hexdigest()


def price(job):
    (root,key,digest),tree,name,folder=job
    path=folder/name/(key+".tsv")
    before=path.is_file()
    data=path.read_bytes() if before else launch(tree,"type-prices.lisp",[str(root)+"/",key])
    rows=list(csv.DictReader(data.decode().splitlines(),delimiter="\t"))
    assert len(rows)==192
    assert all(r["run"]==key and int(r["id"])==i and 0<int(r["search"])<=1250000
               for i,r in enumerate(rows))
    if not before:
        with path.open("xb") as out:
            out.write(data)
    print(key,name,sum(int(r["search"]) for r in rows),flush=True)
    return dict(run=key,source=digest,method=name,rows=sha256(data).hexdigest())


if __name__=="__main__":
    cli=argparse.ArgumentParser(description=__doc__)
    for key in ("integrated","specialized","old","new","folder"):
        cli.add_argument(key,type=Path)
    cli.add_argument("--jobs",type=int,default=1)
    cli.add_argument("--resume",action="store_true")
    o=cli.parse_args()
    trees=(o.old,o.new)
    for name,tree in zip(VERSIONS,trees):
        G["PIN"](tree,name)
        (o.folder/name).mkdir(parents=True,exist_ok=o.resume)
    objects=list(G["models"]((o.integrated.resolve(),o.specialized.resolve())))
    law=finite(trees)
    print("finite",law,flush=True)
    with ThreadPoolExecutor(o.jobs) as pool:
        rows=list(pool.map(price,[(item,t,v,o.folder) for item in objects
                                   for t,v in zip(trees,VERSIONS)]))
    G["save"](o.folder/"versions.tsv",rows)
    (o.folder/"finite.sha256").write_text(law+"\n")

