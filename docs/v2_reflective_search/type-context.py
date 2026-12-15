"""Measure type reachability on real X5 composition dictionaries."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import csv
from hashlib import sha256
import json
from pathlib import Path
import runpy
import subprocess
from types import SimpleNamespace

D=Path(__file__).resolve().parent
PIN=runpy.run_path(str(D/"interfaces.py"))["pin"]
FAMILIES=(("quotientCalls","nolf",(31981,36913)),("syntaxLoop","sdgb",(71317,74729)))


def models(sources,hour="h01"):
    for (revision,flags,seeds),root in zip(FAMILIES,sources,strict=True):
        PIN(root,revision)
        for seed in seeds:
            for flag in flags:
                key=f"{flag}{seed}"
                folder=root/"v2/gates/results"/key
                train=runpy.run_path(str(root/"v2/gates/x5.py"))
                raw=(folder/"manifest.json").read_text()
                inputs=json.loads(raw)["settings"]
                expected,identity=train["fingerprint"](SimpleNamespace(sbcl="sbcl",**inputs))
                assert raw==expected
                state=folder/(hour+".sexp")
                train["verify_checkpoint"](state)
                assert (b':identity #A((64) base-char . "'+identity.encode()+b'")') in state.read_bytes()
                yield root,key,sha256(state.read_bytes()).hexdigest()


def check(lines,key):
    out=list(csv.DictReader(lines.decode().splitlines(),delimiter="\t"))
    assert len(out)==192
    for i,row in enumerate(out):
        assert row["run"]==key and int(row["id"])==i
        assert int(row["cost"])<=int(row["work"])<=int(row["search"])<=1_250_000
        assert int(row["cost"])+int(row["edges"])<=int(row["search"])
        assert int(row["disconnected"])<=int(row["cost"])
        assert int(row["connected"])<=int(row["buildable"])<=int(row["ops"])
    return out


def run(item,data,tree,read=False):
    root,key,digest=item
    path=data/(key+".tsv")
    if read:
        raw=path.read_bytes()
    else:
        cmd=["sbcl","--dynamic-space-size","6000","--script",str(D/"type-context.lisp"),str(root)+"/",key]
        raw=subprocess.check_output(cmd,cwd=tree/"v2")
    rows=check(raw,key)
    if not read:
        with path.open("xb") as out:
            out.write(raw)
    print(key,len(rows),sum(int(r["cost"]) for r in rows),flush=True)
    return rows,dict(run=key,checkpoint=digest,rows=sha256(raw).hexdigest())


def total(key,rows):
    def add(c):
        return sum(int(r[c]) for r in rows)
    def count(c):
        return sum(bool(int(r[c])) for r in rows)
    return dict(run=key,tasks=len(rows),fit=sum(r["status"]=="fit" for r in rows),
                checked=sum(r["verdict"]=="checked" for r in rows),
                no_heads=sum(int(r["connected"])==0 for r in rows),
                affected=count("rejected"),cutoff=sum(r["status"]=="cutoff" for r in rows),
                capped_with_savings=sum(r["status"]=="cutoff" and int(r["rejected"])>0 for r in rows),
                **{k:add(k) for k in ("search","judge","seen","work","rejected","cost","edges",
                                      "disconnected","fuel","analysis")},
                difference=add("cost")+add("edges")-add("analysis"))


def save(path,rows):
    with path.open("x") as out:
        writer=csv.DictWriter(out,fieldnames=rows[0],delimiter="\t",lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)


if __name__=="__main__":
    cli=argparse.ArgumentParser(description=__doc__)
    for name in ("integrated","specialized","tree","output"):
        cli.add_argument(name,type=Path)
    cli.add_argument("--read",type=Path,help="Recompute tables from these saved rows")
    cli.add_argument("--jobs",type=int,default=1)
    o=cli.parse_args()
    PIN(o.tree,"namedLiterals")
    jobs=list(models((o.integrated.resolve(),o.specialized.resolve())))
    base=o.output
    base.mkdir(parents=True)
    data=o.read or base/"raw"
    if not o.read:
        data.mkdir()
    with ThreadPoolExecutor(o.jobs) as pool:
        pairs=list(pool.map(lambda x:run(x,data,o.tree,o.read),jobs))
    save(base/"sources.tsv",[meta for _,meta in pairs])
    by_run=[total(meta["run"],rows) for rows,meta in pairs]
    combined=[total(label,[r for rows,_ in pairs[start:start+8] for r in rows])
              for label,start in (("functions",0),("specialized",8))]
    save(base/"results.tsv",by_run+combined)

