"""Reprice the guards on the frozen function-library releases."""
from pathlib import Path
from hashlib import sha256
from concurrent.futures import ThreadPoolExecutor
from subprocess import run
import argparse
import csv
import json
import runpy

HERE=Path(__file__).resolve().parent
ARMS=("clear","old","solver","separate","balance","separate-words","balance-words")
NAMES=tuple(v+str(seed) for seed in (31981,36913) for v in "nolf")


def checked_program(cmd,root,log):
    with log.open("x") as f:
        run(["sbcl","--dynamic-space-size","7200","--script",*cmd],
            cwd=root,stdout=f,stderr=-2,check=True)


def origin(o,k):
    source=o.releases/k
    file=source/(o.checkpoint+".sexp")
    runpy.run_path(str(o.kernel/"gates/x5.py"))["verify_checkpoint"](file)
    manifest=(source/"manifest.json").read_bytes()
    settings=json.loads(manifest)["settings"]
    assert settings["seed"]==int(k[1:]) and (k[0] in "of")==settings["open_calls"]
    assert settings["admission"]=="general-first" and settings["acquisition"]=="roots"
    assert all(settings[x] for x in ("transport","split","packed","select_inputs"))
    assert (settings["budget"],settings["trial"],settings["panel"])==(5000000,1000000,24)
    return file,sha256(manifest).hexdigest()


def fit(o,k):
    src,_=origin(o,k)
    dest=o.dest/k
    dest.mkdir(parents=True)
    checked_program([HERE/"scope-study.lisp",src,k[0],str(dest)+"/"],o.kernel,dest/"learner.log")
    return k


def plans(o):
    for k in o.runs:
        src,identity=origin(o,k)
        loc=o.dest/k
        index=loc/"states.tsv"
        if not index.exists():
            with index.open("x") as f:
                print("key","arm","sha","use",sep="\t",file=f)
                seen={}
                for a in ARMS:
                    stamp=sha256((loc/(a+".sexp")).read_bytes()).hexdigest()
                    print(k,a,stamp,seen.setdefault(stamp,a),sep="\t",file=f)
        with index.open() as f:
            states=list(csv.DictReader(f,delimiter="\t"))
        assert tuple(s["arm"] for s in states)==ARMS
        for s in states:
            a=s["arm"]
            path=loc/(a+".sexp")
            assert k==s["key"] and sha256(path.read_bytes()).hexdigest()==s["sha"]
            if s["use"]!=a:
                assert (loc/(s["use"]+".sexp")).read_bytes()==path.read_bytes()
            else:
                yield k,a,identity


def evaluate(o,key):
    k,a,identity=key
    dest=o.dest/k/a
    path=o.dest/k/(a+".sexp")
    if o.resume and (dest/"checked").is_file():
        assert (dest/"checked").read_text()==sha256((dest/"tasks.tsv").read_bytes()).hexdigest()
    else:
        dest.mkdir()
        cmd=["gates/x5-score.lisp",path,identity,str(dest)+"/","full","-","1","1","5000000",
             "0","0","1","0","1",str(int(k[0] in "of"))]
        checked_program(cmd,o.kernel,dest/"service.log")
        with (dest/"tasks.tsv").open() as f:
            scored=list(csv.DictReader(f,delimiter="\t"))
        assert len(scored)==256 and all(r["verdict"] in ("checked","wrong","miss") for r in scored)
        (dest/"checked").write_text(sha256((dest/"tasks.tsv").read_bytes()).hexdigest())
    return k,a


if __name__=="__main__":
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument("stage",choices=("learn","score"))
    for arg in ("kernel","releases","dest"):
        cli.add_argument(arg,type=lambda s:Path(s).resolve())
    cli.add_argument("--runs",nargs="+",choices=NAMES,default=NAMES)
    cli.add_argument("--jobs",type=int,default=2)
    cli.add_argument("--checkpoint",default="h02")
    cli.add_argument("--resume",action="store_true")
    o=cli.parse_args()
    what,keys=(fit,o.runs) if o.stage=="learn" else (evaluate,list(plans(o)))
    assert len(set(keys))==len(keys)
    with ThreadPoolExecutor(max_workers=o.jobs) as pool:
        for done in pool.map(lambda key:what(o,key),keys):
            print("Finished",done,flush=True)

