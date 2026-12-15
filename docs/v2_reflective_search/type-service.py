"""Compare two consumers on immutable syntaxLoop agendas.

Configure against the original sources and journal. Save the receiving
version tags separately. The output can never resume the training run.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
import csv
from hashlib import sha256
import json
from pathlib import Path
import runpy
from types import SimpleNamespace

D=Path(__file__).resolve().parent
H=runpy.run_path(str(D/"type-prices.py"))
G=H["G"]
P=runpy.run_path(str(D/"specialized.py"))
I=runpy.run_path(str(D/"interfaces.py"))


def digest(path):
    return sha256(path.read_bytes()).hexdigest()


def configure(src,old,new,dest,hour,resume):
    jobs=[]
    for version,tree in zip(("syntaxLoop",*H["VERSIONS"]),(src,old,new)):
        G["PIN"](tree,version)
    def read(tree):
        return runpy.run_path(str(tree/"v2/gates/x5-score.py"))
    scorer=read(src)
    backends=[(v,read(t),digest(t/"SHA256SUMS")) for v,t in zip(H["VERSIONS"],(old,new))]
    assert (old/"v2/forest.lisp").read_bytes()!=(new/"v2/forest.lisp").read_bytes()
    def code(tree):
        return {l[66:]:l[:64] for l in (tree/"SHA256SUMS").read_text().splitlines() if l[66:]!="v2/forest.lisp"}
    assert code(old)==code(new)
    for k in P["VARIANTS"]:
        for n in P["SEEDS"]:
            key=f"{k}{n}"
            run=src/"v2/gates/results"/key
            setup=dest/key
            setup.mkdir(parents=True,exist_ok=resume)
            o=SimpleNamespace(run=run,state=run/f"{hour}.sexp",out=setup,heap=6500,
                              budget=5_000_000,limit=0,checkpoint=hour,diagnostic=False,
                              expressions=P["PAIRS"],arms=["full"],skip_ablations=True,sbcl="sbcl",resume=resume)
            runtime=scorer["configure"](o)
            ticket=json.loads((setup/"score.json").read_text())
            for version,target,manifest in backends:
                for name,ref in ticket["inputs"].items():
                    assert digest(target["DATA"]/name)==ref
                where=setup/version
                where.mkdir(exist_ok=resume)
                path=where/"consumer.json"
                ids=dict(training=ticket["training"],state=ticket["state"],version=version,
                         receiver=manifest,score=digest(setup/"score.json"))
                if not path.is_file():
                    path.write_text(json.dumps(ids,sort_keys=True)+"\n")
                assert json.loads(path.read_text())==ids
                jobs.append((key,version,target,SimpleNamespace(**{**vars(o),"out":where}),runtime))
    return jobs


def job(options,reference=None):
    key,version,target,o,runtime=options
    trial=target["worker"](o,runtime,"full")
    folder=o.out/"full"
    assert target["verified_report"](folder)==trial
    cases=I["table"](folder/"tasks.tsv")
    assert len(cases)==288 and {r["task"] for r in cases}==target["expected_tasks"](o)
    assert all(int(r["search"])<=o.budget and r["verdict"] in ("miss","wrong","checked") for r in cases)
    if reference:
        prev=reference/key/version/"full"
        target["verified_report"](prev)
        def deterministic(rows):
            return [{k:v for k,v in r.items() if k not in ("seconds","cpu","allocated","bytes","elapsed")}
                    for r in rows]
        assert deterministic(cases)==deterministic(I["table"](prev/"tasks.tsv"))
    print(key,version,trial["checked"],trial["wrong"],flush=True)


if __name__=="__main__":
    cli=argparse.ArgumentParser(description=__doc__)
    for key in ("src","old","new","dest"):
        cli.add_argument(key,type=lambda p:Path(p).resolve())
    cli.add_argument("--hour",default="h01")
    cli.add_argument("--jobs",type=int,default=1)
    cli.add_argument("--resume",action="store_true")
    cli.add_argument("--reference",type=Path)
    args=cli.parse_args()
    jobs=configure(args.src,args.old,args.new,args.dest,args.hour,args.resume)
    with ThreadPoolExecutor(args.jobs) as pool:
        list(pool.map(lambda item:job(item,args.reference),jobs))

