"""Follow every X5 definition through a paired admission experiment.

Use hourly.py before this script. It checks whole campaigns and omissions.
Here we also follow a name through both views and incomplete campaigns.
An offer that wasn't heard in a winning program may never get a vote.
A vote for a group including a name is not necessarily about that name.
"""
from argparse import ArgumentParser
from collections import Counter, defaultdict
from pathlib import Path
import csv
import runpy


HERE = Path(__file__).resolve().parent
loader = runpy.run_path(str(HERE / "partition.py"))
properties = loader["properties"]
record = loader["record"]
ROLES = (":general", ":witness")


def read(p):
    with p.open() as f:
        return list(csv.DictReader(f, delimiter="\t"))


def write(dest, rows):
    with dest.open("w") as f:
        table = csv.DictWriter(f, fieldnames=list(rows[0]), delimiter="\t", lineterminator="\n")
        table.writeheader()
        table.writerows(rows)


def entries(info):
    rows = read(info / "entries.tsv")
    names = {r["name"]:r for r in rows}
    assert len(names)==len(rows)
    return names


def trace(run, begin, end, margins, tables):
    """Collect unique names, and separately count repeated votes."""
    first = run / "score" / begin / "info"
    last = run / "score" / end / "info"
    old, new = entries(first), entries(last)
    def active(group):
        return {k for k,r in group.items() if int(r["active"])}
    # Step is authoritative. Check beside the two exports in case
    # the state was published in the middle of a campaign.
    cut = int(read(first/"jobs.tsv")[-1]["step"])
    assert set(old)=={k for k,r in new.items() if int(r["step"])<=cut}
    for n in old:
        assert all(new[n][k]==old[n][k] for k in ("name","kind","hour","step","program"))
    census = defaultdict(Counter)
    votes = defaultdict(Counter)
    base = set()
    pending = None
    with (run/"events.sexp").open() as f:
        for row in read(last/"jobs.tsv"):
            line = next(f)
            step = int(row["step"])
            if row["kind"] in ("campaign","ablate"):
                event = properties(line)
                assert event[":step"]==step and event[":work"]==int(row["cells"])
                d = record(event[":details"])
                period = "late" if step>cut else "early"
                bill = votes[period]
                if row["kind"]=="campaign":
                    assert d[":channel"]==":paired" and pending is None
                    pending = set(d[":proposed"])
                    assert pending <= set(new)
                    eligible = pending | base
                    for n in pending:
                        eligible.update(x for x in new[n]["deps"].split(",") if x)
                    assert eligible <= set(new)
                    for n in pending:
                        census[n]["offered"] += 1
                    for g in d[":groups"]:
                        assert g[0] in ROLES
                        for n in g[1:]:
                            census[n]["grouped"] += 1
                    for g in d.get(":probes",()):
                        assert g[:2]==(":probe",":general") and len(g)==3
                        census[g[-1]]["probe"] += 1
                assert pending is not None
                cost = event[":work"]
                bill.update(jobs=1, cells=cost)
                if ":keep" in d and d[":mode"] in (":groups",":probe"):
                    role, *names = d[":name"]
                    assert role in ROLES and names and set(names)<=eligible, (run.name, step, role, set(names)-eligible)
                    win = int(bool(d[":keep"]))
                    probe = int(d[":mode"]==":probe")
                    assert not (probe and win) or d[":uses"]>0
                    fresh = set(names)&pending
                    bill.update(votes=1, includes_offer=int(bool(fresh)),
                                old_only=int(not fresh),
                                incumbent_only=int(not fresh and set(names)<=base),
                                includes_dependency=int(bool(set(names)-pending-base)),
                                victories=win, for_offer=win*int(bool(fresh)),
                                probes=probe, probe_wins=probe*win, probe_cells=probe*cost,
                                used_probes=int(probe and d[":uses"]>0),
                                isolated=int(len(names)==1 and bool(fresh)))
                    for n in names:
                        census[n].update(votes=1, carried=win, voted_while_pending=int(n in pending),
                                         probe_checked=int(probe and d[":uses"]>0),
                                         probe_won=probe*win)
                if ":admitted" in d:
                    after = set(d[":active"])
                    assert set(d[":admitted"])==after-base and set(d[":retired"])==base-after
                    bill.update(closed=1, added=len(after-base), retired=len(base-after))
                    for n in after-base:
                        census[n]["added"] += 1
                    for n in base-after:
                        census[n]["lost"] += 1
                    base = after
                    pending = None
            if step==cut:
                assert base==active(old)
    assert base==active(new) and set(census)<=set(new)
    assert {k for k,h in margins if h==end}==base
    bills = "jobs cells votes includes_offer old_only incumbent_only includes_dependency isolated victories for_offer probes probe_wins used_probes probe_cells closed added retired".split()
    for period in ("early","late"):
        bill = votes[period]
        assert bill["votes"]==bill["includes_offer"]+bill["old_only"]
        tables["votes"].append(dict(run=run.name,period=period,**{k:bill[k] for k in bills}))
    sums = defaultdict(Counter)
    for n,r in new.items():
        c = census[n]
        later = n not in old
        m = margins.get((n,end))
        assert c["added"]-c["lost"] == int(n in base)
        if begin=="h01":
            assert later == (int(r["hour"])>1)
        flags = {k:int(c[k]>0) for k in "offered grouped probe votes voted_while_pending carried probe_checked probe_won added lost".split()}
        flags.update(names=1, active=int(n in base), general=int(r["general"]), witness=int(r["witness"]),
                     directly_used=int(bool(m and int(m["direct"])>0)),
                     strict=int(bool(m and int(m["strict_on_test"]))),
                     strict_paid_use=int(bool(m and int(m["direct"])>0 and int(m["strict_on_test"]) and int(m["paid_saved"])>0)))
        assert int(r["active"]) == int(bool(flags["general"] or flags["witness"]))
        for kind in ("all", r["kind"]):
            sums["late" if later else "early",kind].update(flags)
    for (period,kind), total in sorted(sums.items()):
        tables["names"].append(dict(run=run.name, period=period,kind=kind,**total))
    differences = dict(run=run.name, left=len(old), right=len(new), added=len(base-active(old)),
                       retired=len(active(old)-base), unfinished=int(pending is not None))
    for field in ("general","witness","guard","probe"):
        differences[field+"_changed"] = sum(old[n][field]!=new[n][field] for n in active(old)&base)
    tables["deployment"].append(differences)

def effects(run, begin, end, tables):
    def panel(key, arm):
        rows = read(run/"score"/key/arm/"tasks.tsv")
        index = {r["task"]:r for r in rows}
        assert len(index)==len(rows)
        return index
    def delta(a,b):
        assert a.keys()==b.keys()
        cov = Counter()
        def paid(r):
            return int(r["search"])+int(r["verification"])
        for task,l in a.items():
            r = b[task]
            plus, minus = int(r["verdict"]=="checked"),int(l["verdict"]=="checked")
            cov.update(tasks=1, changed_program=int(l["program"]!=r["program"]),
                       changed_result=int(l["verdict"]!=r["verdict"]), changed_price=int(paid(l)!=paid(r)),
                       delta=plus-minus, gain=max(0,plus-minus), loss=max(0,minus-plus),
                       wrong=int(r["verdict"]=="wrong")-int(l["verdict"]=="wrong"),
                       saved=paid(l)-paid(r))
        return cov
    left = panel(begin,"full")
    right = panel(end,"full")
    def compare(key,arm,change):
        tables["effects"].append(dict(run=run.name,key=key,arm=arm,**change))
    compare("growth","full",delta(left,right))
    for arm in ("library","no-words","no-guards","no-policy","no-theory"):
        if not all((run/"score"/key/arm/"tasks.tsv").exists() for key in (begin,end)):
            continue
        a,b = panel(begin,arm),panel(end,arm)
        compare("growth",arm,delta(a,b))
        compare(begin,arm,delta(a,left))
        compare(end,arm,delta(b,right))


def report(o):
    o.out.mkdir(parents=True,exist_ok=True)
    margin = defaultdict(dict)
    for row in read(o.reports/"returns"/"margins.tsv"):
        margin[row["run"]][row["name"], "h%02d" % int(row["hour"])]=row
    tables = defaultdict(list)
    for name in sorted(margin):
        folder=o.tree/"v2"/"gates"/"results"/name
        trace(folder,"h01","h10",margin[name],tables)
        effects(folder,"h01","h10",tables)
    for name, results in tables.items():
        write(o.out/(name+".tsv"),results)


if __name__=="__main__":
    parser=ArgumentParser(description=__doc__)
    for k in ("tree","reports","out"):
        parser.add_argument(k,type=Path)
    report(parser.parse_args())
