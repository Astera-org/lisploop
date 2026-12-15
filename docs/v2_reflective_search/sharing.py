"""Replay the nested library call experiment. Timings and allocations are descriptive."""
import argparse
import hashlib
import runpy
import subprocess
import sys
import tarfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

D = Path(__file__).resolve().parent
T = D / "results" / "sharing"
io = runpy.run_path(str(D / "demand-service.py"))
read, write = io["inspect"], io["write"]
keys = ["id", "scope", "names", "work", "status", "candidates", "result", "judge", "program"]
counters = "calls hits saved billed inside inner-hits inner-saved short stored words entries".split()
scopes = ("active","roots","archive")
methods = [("bare","000")] + [(m,format(i,"03b")) for i in range(8) for m in ("logical","paid")]


def check_rows(file, mode):
    raw = read(file)
    assert len(raw)==576, file
    for r, (scope, i) in zip(raw, ((s,j) for s in scopes for j in range(192)), strict=True):
        assert r["mode"]==mode and r["scope"]==scope and int(r["id"])==i
        assert r["result"] in ("checked","wrong","missing")
        assert (r["program"]=="nil") == (r["result"]=="missing")
        assert 0 <= int(r["work"]) <= 1250000
        assert 0 <= int(r["entries"]) <= min(int(r["stored"]), 32768)
        assert 0 <= int(r["inner-saved"]) <= int(r["saved"])
        assert 0 <= int(r["inner-hits"]) <= int(r["hits"]) <= int(r["calls"])
        assert int(r["inside"]) <= int(r["calls"])
        if mode=="bare":
            assert all(int(r[k])==0 for k in counters)
    return raw


def rerun(work, data, jobs, compare):
    work.mkdir(parents=True)
    for version in ("calls0","groundShare"):
        subprocess.run([sys.executable, "-I", D/"versions.py","restore",version,work/version,
                        "--replica",data],check=True)
    checkpoint = work/"c90000000000.sexp"
    source = D/"results"/"forecast"/"live"/"plain-20477.tar.xz"
    with tarfile.open(source) as src:
        checkpoint.write_bytes(src.extractfile(checkpoint.name).read())
    assert hashlib.sha256(checkpoint.read_bytes()).hexdigest()==(compare/"checkpoint.sha256").read_text().split()[0]
    (work/"trials").mkdir()
    def run(item):
        mode, code = item
        version = "calls0" if code=="000" else "groundShare"
        file = work/"trials"/f"{mode}-{code}.tsv"
        with file.open("x") as out:
            print(file.name, flush=True)
            subprocess.run(["sbcl","--noinform","--dynamic-space-size","12000","--script",
                            D/"sharing.lisp",checkpoint,mode,"1","1250000",code],
                           cwd=work/version/"v2", stdout=out, check=True)
        for a,b in zip(read(compare/"trials"/file.name),read(file),strict=True):
            assert all(a[k]==b[k] for k in [*keys,"mode",*counters]), (file,a,b)
    with ThreadPoolExecutor(max_workers=jobs) as pool:
        list(pool.map(run,methods))
    with (work/"fuel.txt").open("x") as out:
        subprocess.run(["sbcl","--noinform","--script",D/"sharing-fuel.lisp"],
                       cwd=work/"groundShare"/"v2",stdout=out,check=True)
    assert (work/"fuel.txt").read_bytes()==(compare/"fuel.txt").read_bytes()


def checked(r):
    return r["result"]=="checked"


def summary(work):
    totals, changes = [], []
    for mode, code in methods:
        trial = check_rows(work/"trials"/f"{mode}-{code}.tsv",mode)
        if mode=="bare":
            control = trial
        if mode=="logical":
            for a,b in zip(control,trial,strict=True):
                assert all(a[k]==b[k] for k in keys), (code,a,b)
        for scope in scopes:
            pairs = [(a,b) for a,b in zip(control,trial,strict=True) if b["scope"]==scope]
            rows = [b for a,b in pairs]
            both = [(a,b) for a,b in pairs if checked(a) and checked(b)]
            total = {k:sum(int(b[k]) for b in rows)
                     for k in ["work","cpu","bytes","judge","candidates",*counters]}
            assert len({b["names"] for b in rows})==1
            totals.append(dict(scope=scope, mode=mode, code=code, names=rows[0]["names"],
                               checked=sum(map(checked,rows)), wrong=sum(b["result"]=="wrong" for b in rows),
                               gained=sum(checked(b) and not checked(a) for a,b in pairs),
                               lost=sum(checked(a) and not checked(b) for a,b in pairs),
                               common=len(both), old=sum(int(a["work"]) for a,b in both),
                               new=sum(int(b["work"]) for a,b in both),
                               max_entries=max(int(r["entries"]) for r in rows),
                               max_words=max(int(r["words"]) for r in rows),
                               net=total["saved"]-total["billed"], **total))
            for a,b in pairs:
                fields = ("result","program","status")
                if any(a[k]!=b[k] for k in fields):
                    changes.append(dict(scope=scope, code=code, id=a["id"],
                                        **{"old-"+k:a[k] for k in fields}, **{k:b[k] for k in fields}))
    write(work/"totals.tsv",totals)
    write(work/"changes.tsv",changes)


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("work",type=Path)
    p.add_argument("--data",type=Path,help="Reproduce from scratch using the X5 retry-order frame.")
    p.add_argument("--compare",type=Path,default=T)
    p.add_argument("--jobs",type=int,default=3)
    o=p.parse_args()
    if o.data:
        rerun(o.work.resolve(),o.data,o.jobs,o.compare)
    summary(o.work)
