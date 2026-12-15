"""Reprice every new definition after the first hour of cross."""
from argparse import ArgumentParser
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha256
import json
from itertools import product
from pathlib import Path
import subprocess


HERE = Path(__file__).resolve().parent
NAMES = tuple(a+str(k) for a,k in product("ptru",(14503,17891)))
BUDGETS = (1_000_000, 5_000_000)


def reprice(o, case):
    name,cap=case
    prior=o.kernel/"gates"/"results"/name
    data=(prior/"manifest.json").read_bytes()
    flags=json.loads(data)["settings"]
    assert flags["seed"]==int(name[1:]) and flags["transport"]==(name[0] in "tu")
    assert flags["relations"]==(name[0] in "ru")
    assert flags["split"] and flags["packed"] and flags["admission"]=="witness-first"
    assert (flags["budget"],flags["trial"],flags["panel"],flags["batch"])==(5_000_000,1_000_000,24,24)
    folder = o.raw/str(cap)
    folder.mkdir(parents=True,exist_ok=True)
    cmd=["sbcl","--dynamic-space-size","9000","--script",HERE/"late.lisp",
         str(prior)+"/",sha256(data).hexdigest(),str(int(flags["transport"])),str(int(flags["relations"])),
         str(cap),folder/(name+".tsv")]
    print("Starting", name, cap, flush=True)
    with (folder/(name+".txt")).open("x") as f:
        subprocess.run(cmd,cwd=o.kernel,stdout=f,stderr=subprocess.STDOUT,check=True)
    print("Finished", name, cap, flush=True)


def main():
    p=ArgumentParser(description=__doc__)
    for a in ("kernel","raw"):
        p.add_argument(a,type=lambda s:Path(s).resolve())
    p.add_argument("--names",nargs="+",choices=NAMES,default=NAMES)
    p.add_argument("--cells",type=int,nargs="+",choices=BUDGETS,default=BUDGETS)
    p.add_argument("--jobs",type=int,default=2)
    o=p.parse_args()
    with ThreadPoolExecutor(max_workers=o.jobs) as pool:
        list(pool.map(lambda pair: reprice(o,pair),[(name,k) for k in o.cells for name in o.names]))


if __name__=="__main__":
    main()
