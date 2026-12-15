"""Keep the task pairing across allocation strategies and policies."""
import argparse
from collections import defaultdict
from pathlib import Path
import runpy

P = runpy.run_path(str(Path(__file__).with_name("row-report.py")))
MODES = P["DEFAULTS"]


def pairs(root,draw):
    def results(label):
        source = root / label
        if draw != "dev":
            source /= draw
        return dict(P["decisions"](source, MODES))
    late, early = results("late"), results("early")
    assert late.keys() == early.keys()
    for key in late:
        for m in MODES:
            r = late[key][m]
            assert r["classes"] == r["edges"] == 0
            yield key, m, m, r, early[key][m]
            if m != "plain":
                yield key, "plain", m, late[key]["plain"], early[key][m]


def compare(root, draws):
    summary, changes = defaultdict(list), []
    for draw in draws:
        for (suite,i),a,b,u,v in pairs(root,draw):
            for family in (suite,"all"):
                summary[draw,family,a,b].append((u,v))
            if any(u[k]!=v[k] for k in ("program","verdict","status","errors")):
                changes.append(dict(draw=draw,suite=suite,id=i,late=a,early=b,
                    old=u["verdict"],new=v["verdict"],old_status=u["status"],new_status=v["status"],
                    old_errors=u["errors"],new_errors=v["errors"],prior=u["work"],now=v["work"],
                    first=u["program"],second=v["program"]))
    rows=[]
    for (draw,part,a,b),group in sorted(summary.items()):
        same=[(x,y) for x,y in group if x["verdict"]==y["verdict"]=="checked"]
        changeset={k+"_"+v:sum(x["verdict"]!=v==y["verdict"] for x,y in sides)
                   for k,sides in (("gained",group),("lost",[(y,x) for x,y in group]))
                   for v in ("checked","wrong")}
        rows.append(dict(draw=draw,suite=part,late=a,early=b,n=len(group),**changeset,
            shared=len(same),prior=sum(x["work"] for x,y in group),paid=sum(y["work"] for x,y in group),
            cheaper=sum(x["work"]>y["work"] for x,y in group),dearer=sum(x["work"]<y["work"] for x,y in group),
            saved=sum(x["work"]-y["work"] for x,y in group),
            total_saved=sum(x["total"]-y["total"] for x,y in group),
            common_cost=sum(x["work"] for x,y in same),
            common_saved=sum(x["work"]-y["work"] for x,y in same),
            program_changes=sum(x["program"]!=y["program"] for x,y in group),
            verdict_changes=sum(x["verdict"]!=y["verdict"] for x,y in group)))
    return rows,changes


if __name__=="__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("raw",type=Path)
    parser.add_argument("out",type=Path)
    parser.add_argument("--draws",nargs="+",default=["dev","20270703","20270717"])
    opt = parser.parse_args()
    rows, changes = compare(opt.raw,opt.draws)
    opt.out.mkdir(parents=True,exist_ok=True)
    P["save"](opt.out/"paired.tsv",rows)
    P["save"](opt.out/"changes.tsv",changes)
