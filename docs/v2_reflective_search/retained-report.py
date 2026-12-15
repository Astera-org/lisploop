"""Audit the cost and outcomes of carrying evidence between teacher calls."""
import argparse
from pathlib import Path
import runpy

R = runpy.run_path(str(Path(__file__).with_name("retained-run.py")))
arms, modes = R["ARMS"], R["MODES"]
panels, read, write = (R["lift"][k] for k in ("PANELS", "read", "write"))
counts = "paid oracle reconsider labels rounds near far judge callback demands published matched same skipped graphs overhead cpu-us bytes".split()
metrics = "published matched same skipped graphs overhead".split()


def collect(src, shards):
    db = {}
    for panel, (_, n, suites) in panels.items():
        for j in range(shards):
            rows = list(read(src / f"{panel}-{j}.tsv"))
            assert len(rows) == len(range(j, n, shards))*len(suites)*len(R["METHODS"])
            for r in rows:
                sig = panel, r["suite"], int(r["id"])
                assert sig[1] in suites and 1 <= sig[2] <= n and (sig[2]-1) % shards == j
                m = r["method"]
                assert m in R["METHODS"] and (sig,m) not in db
                for k in counts:
                    r[k] = int(r[k])
                    assert r[k] >= 0
                assert r["oracle"]+r["reconsider"] <= r["paid"] <= 5_000_000
                assert r["callback"]+r["demands"] <= r["paid"] and r["overhead"] <= r["paid"]
                assert r["labels"] <= 7 and 1 <= r["rounds"] <= 8
                assert r["graphs"] <= r["same"] <= r["matched"] <= r["published"]
                if r["skipped"]:
                    assert r["same"]
                if m.endswith("-fresh"):
                    assert not any(r[k] for k in metrics)
                if not m.endswith("-graph"):
                    assert r["graphs"] == 0
                if m.endswith("-traces"):
                    assert r["same"] == 0
                assert max(r["near"],r["far"]) <= 96
                verdict = r["verdict"]
                assert verdict in ("sound","impostor","unsolved","budget","underdetermined","rounds")
                assert (verdict=="sound") == (r["near"]+r["far"]==192)
                candidate = verdict in ("sound","impostor")
                assert (r["program"]!="none") == (r["judge"] > 0) == candidate
                if candidate:
                    assert r["status"]=="solved"
                db[sig,m] = r
    keys = sorted({s for s,_ in db})
    assert len(keys) == sum(n*len(s) for _,n,s in panels.values())
    return db,keys


def group(db, keys, label, base, method):
    pairs = [(db[s,base],db[s,method]) for s in keys]
    same = [(a,b) for a,b in pairs if a["verdict"]==b["verdict"]=="sound"]
    def change(verdict):
        return [sum(a["verdict"]!=verdict and b["verdict"]==verdict for a,b in pairs),
                sum(a["verdict"]==verdict and b["verdict"]!=verdict for a,b in pairs)]
    gains, losses = change("sound")
    errors, fixed = change("impostor")
    return dict(panel=label, base=base, method=method, cases=len(keys),
                good=len(same)+gains, wrong=sum(b["verdict"]=="impostor" for a,b in pairs),
                gains=gains, losses=losses, errors=errors, fixed=fixed,
                common=len(same), changed=sum(a["program"]!=b["program"] for a,b in pairs),
                saved=sum(a["paid"]-b["paid"] for a,b in pairs),
                common_saved=sum(a["paid"]-b["paid"] for a,b in same),
                cheaper=sum(a["paid"]>b["paid"] for a,b in pairs),
                dearer=sum(a["paid"]<b["paid"] for a,b in pairs),
                eligible=sum(b["labels"]>0 for a,b in pairs),
                **{"n_"+k:sum(b[k]>0 for a,b in pairs) for k in metrics},
                **{k:sum(b[k] for a,b in pairs) for k in counts})


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("src",type=Path)
    p.add_argument("out",type=Path)
    p.add_argument("--shards",type=int,default=2)
    p.add_argument("--pilot",action="store_true",help="also exclude known selector pilot from a separate summary")
    a = p.parse_args()
    db,keys = collect(a.src, a.shards)
    groups = {"all": keys}
    if a.pilot:
        groups["minus-pilot"] = [s for s in keys if s[0]!="selectors" or (s[2]-1)%8]
        assert len(keys)-len(groups["minus-pilot"]) == 32
    groups.update({p:[s for s in keys if s[0]==p] for p in panels})
    rows = []
    changes = []
    for arm in arms:
        base = arm+"-fresh"
        for mode in modes:
            m = arm+"-"+mode
            for label,subset in groups.items():
                rows.append(group(db,subset,label,base,m))
            for s in keys:
                x,y = db[s,base],db[s,m]
                if any(x[k]!=y[k] for k in ("verdict","labels","program")):
                    changes.append(dict(panel=s[0],suite=s[1],id=s[2],method=m,
                                        before=x["verdict"],after=y["verdict"],
                                        given=x["labels"],now=y["labels"],
                                        saved=x["paid"]-y["paid"],matches=y["matched"],
                                        skipped=y["skipped"],old=x["program"],new=y["program"]))
    a.out.mkdir(exist_ok=True,parents=True)
    write(a.out/"summary.tsv",rows)
    if changes:
        write(a.out/"changes.tsv",changes)
    print(len(db),"decisions",len(changes),"changes")


if __name__ == "__main__":
    main()
