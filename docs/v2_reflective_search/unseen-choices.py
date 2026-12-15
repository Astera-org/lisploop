"""Probe, group and admission histories. Counts stop at the requested release."""
from pathlib import Path
import csv
import subprocess

D = Path(__file__).resolve().parent


def table(path):
    with path.open() as f:
        return list(csv.DictReader(f,delimiter="\t"))


def values(text):
    return set(text.split(",")) if text else set()


def read(kernel, run, out, mode, source):
    out.mkdir(parents=True)
    subprocess.run(["sbcl","--dynamic-space-size","10000","--script",D/"unseen-read.lisp",mode,
                    str(run.resolve())+"/",source,str(out.resolve())+"/"],check=True,cwd=kernel)
    if mode=="resume":
        row, = table(out/"restart.tsv")
        assert (int(row["steps"]),int(row["resume"]))==(120,80) and int(row["pending"])>0
        return
    proposals,votes,dictionaries = [table(out/(k+".tsv")) for k in ("proposals","probes","deployed")]
    return proposals,votes,dictionaries


def at(observations, entries, jobs, active, tables, **key):
    limit = len(jobs)
    proposals, votes, dictionaries = observations
    by_step = {int(r["campaign"]):r for r in dictionaries if int(r["step"])<=limit}
    assert len(by_step)==sum(int(r["step"])<=limit for r in dictionaries)
    done = values(list(by_step.values())[-1]["active"]) if by_step else set()
    assert done==active
    tried = {(int(r["campaign"]),r["name"]):r for r in votes if int(r["step"])<=limit}
    assert len(tried)==sum(r["mode"]=="probe" for r in jobs)
    checks = []
    for e in proposals:
        step = int(e["campaign"])
        if step>limit:
            continue
        n = e["name"]
        assert entries[n]["kind"]==e["origin"] and int(entries[n]["step"])<=step
        trial = tried.get((step,n))
        if trial:
            assert int(e["proposed"]) and not int(e["groups"])
            j = jobs[int(trial["step"])-1]
            assert j["cells"]==trial["work"] and j["nomination"]==trial["nominate"]
            assert (j["keep"]=="t")==bool(int(trial["accepted"]))
            checks.append((step,n))
        admitted = n in values(by_step[step]["admitted"]) if step in by_step else None
        if trial and int(trial["accepted"]):
            assert not int(trial["skipped"]) and int(trial["uses"])>0 and int(trial["qualifies"])
        tables["path"].append(dict(key,**e,
            step=trial["step"] if trial else "",vote_work=int(trial["work"]) if trial else 0,
            uses=int(trial["uses"]) if trial else 0,approved=int(trial["accepted"]) if trial else 0,
            resolved=int(admitted is not None),admitted=int(bool(admitted)),active=int(n in active)))
    assert set(checks)==set(tried) and len(checks)==len(tried)
    items = [r for r in tables["path"] if all(r[k]==v for k,v in key.items())]
    def summary(group, rows):
        tests = [r for r in rows if r["step"]]
        passed = [r for r in tests if r["approved"]]
        return dict(key,category=group,proposed=len(rows),names=len(set(r["name"] for r in rows)),
                grouped=sum(int(r["groups"])>0 for r in rows),eligible=sum(int(r["eligible"]) for r in rows),
                scheduled=sum(int(r["proposed"]) for r in rows),trials=len(tests),
                work=sum(r["vote_work"] for r in tests),used=sum(r["uses"]>0 for r in tests),
                approved=len(passed),confirmed=sum(r["admitted"] for r in passed),
                pending=sum(not r["resolved"] for r in passed),
                admitted=sum(r["admitted"] for r in rows),surviving=len(set(r["name"] for r in passed if r["active"])))
    for category in ("all","exclusive","lifted"):
        rows = items if category=="all" else [r for r in items if int(r[category])]
        tables["choices"].append(summary(category,rows))
    return {r["name"] for r in items if r["approved"] and r["admitted"]}, \
           {r["name"] for r in items if int(r["lifted"])}

