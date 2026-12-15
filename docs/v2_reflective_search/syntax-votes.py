"""Check the two separate decisions on every recorded X5 guidance vector.

Read only a committed prefix. Derive the lifetime of each syntax model
from successful votes and scope changes, including failed tests of
withdrawal saved inside a refit.
"""
from pathlib import Path
import runpy

ROOT = Path(__file__).resolve().parent
C = runpy.run_path(str(ROOT/"campaigns.py"))
rank, record, properties = (C[k] for k in ("rank","record","properties"))


def stage(old, new, cap, enabled=True):
    assert len(old)==len(new)
    for before, after in zip(old,new):
        assert before[0] in rank and after[0] in (*rank,":skipped")
        assert 0<=before[2]<=cap and 0<=after[2]<=cap
    order = sorted(range(len(old)),key=lambda i:-rank[old[i][0]])
    stopped, tried = not enabled, 0
    for i in order:
        if stopped:
            assert new[i]==(":skipped",".",0)
        else:
            assert new[i][0] in rank
            tried += 1
            stopped = rank[new[i][0]] < rank[old[i][0]]
    if stopped:
        return "loss" if enabled else "skipped", tried
    if C["improves"](new,old):
        return ("outcome" if any(a[0]!=b[0] for a,b in zip(new,old)) else "cost"),tried
    return "flat",tried


def check(d):
    old,new = d[":trials-before"],d[":trials-after"]
    assert len(old)==len(new)==88 and d[":screen-size"]==24
    for k,rows in ((":before",old),(":after",new)):
        C["S"]["audit_vector"](rows,d[k],5000000,88)
    a,n = stage(old[:24],new[:24],1000000)
    b,m = stage(old[24:],new[24:],5000000,a in ("outcome","cost"))
    keep = b in ("outcome","cost")
    assert bool(d[":keep"]) == keep
    return dict(screen=a, screen_cases=n, confirm=b, confirm_cases=m, keep=int(keep),
                old=sum(v[2] for v in old), new=sum(v[2] for v in new))


def decisions(run, steps):
    live=0
    invalidated=0
    grades=[]
    with (run/"events.sexp").open() as src:
        for step in range(1,steps+1):
            line=next(src)
            assert line.startswith(f"(:step {step} :job :")
            if not any(s in line for s in (" :screen-size ", " :job :productions ", " :admitted ")):
                continue
            e=properties(line.replace("#(","("))  # The policy payload contains vectors.
            d=record(e[":details"])
            if ":admitted" in d:
                assert e[":job"]==":ablate" and d[":channel"]==":paired"
                if live and (d[":admitted"] or d[":retired"]):
                    live=0
                    invalidated+=1
            if ":screen-size" not in d:
                if e[":job"]==":productions":
                    assert d[":status"]==":inactive"
                continue
            trials=[d]
            if d.get(":withdrawal"):
                prior=record(d[":withdrawal"])
                assert prior[":mode"]==":withdraw" and not prior[":keep"] and prior[":trials-before"]==d[":trials-before"]
                trials.insert(0,prior)
            for j,trial in enumerate(trials):
                q=check(trial)
                scope=e[":job"]==":productions"
                mode=trial[":mode"][1:] if scope else "price"
                through=trial[":through"] if scope else 0
                generation=trial.get(":generation",0) if scope else 0
                before=live
                if scope:
                    if mode=="fit":
                        assert through==e[":solved"] and 0<generation<=e[":work"]
                        assert bool(live)==(j==1)
                        if q["keep"]:
                            live=through
                    else:
                        assert mode=="withdraw" and through==live and live>0 and not generation
                        if q["keep"]:
                            live=0
                # Count the enclosing job's price once, including nested withdrawals.
                grades.append(dict(run=run.name,step=step,kind=e[":job"][1:],mode=mode,
                                   work=e[":work"] if trial is d else 0, generation=generation,
                                   through=through,before=before,after=live,invalidated=invalidated,**q))
    return grades,live,invalidated

