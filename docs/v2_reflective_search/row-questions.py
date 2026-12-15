"""Apply all graph, label and pricing checks to the paired teacher runs."""
from collections import defaultdict
from itertools import combinations
from pathlib import Path
import argparse
import runpy

HERE = Path(__file__).parent
P = runpy.run_path(str(HERE / "function-query-report.py"))
save = runpy.run_path(str(HERE / "row-report.py"))["save"]


def agreed(path,all_policies=False):
    jobs = P["read"](path) if all_policies else P["read"](path,["agreed"])
    return {k:v["agreed"] for k,v in jobs.items()}


def run(o):
    out = defaultdict(list)
    for draw,source in [("20270526","primary"),("20270616","next")]:
        runs = {"late":agreed(o.base/source,True)}
        if source=="primary":
            assert runs["late"]==agreed(o.raw/draw/"late")
        for mode in ("plain","test","ask"):
            runs[mode]=agreed(o.raw/draw/mode)
        if o.merged:
            runs["merged"]=agreed(o.merged/draw)
        for label,items in runs.items():
            assert items.keys()==runs["late"].keys()
            out["totals"].append(dict(draw=draw,policy=label,**P["summary"](list(items.values()))))
        for a,b in combinations(runs,2):
            paired=[(runs[a][k],runs[b][k]) for k in sorted(runs[a])]
            row=dict(draw=draw,before=a,after=b)
            out["paired"].append(dict(row,**P["pair"](paired)))
            for x,y in paired:
                if any(x[k]!=y[k] for k in ("status","verdict","program","added","rival")):
                    out["changes"].append(dict(row,name=x["name"],id=x["id"],previous=x["verdict"],
                        now=y["verdict"],old_status=x["status"],new_status=y["status"],
                        paid=x["paid"],cost=y["paid"],old_labels=x["added"],new_labels=y["added"],
                        old_program=x["program"],new_program=y["program"],old_rival=x["rival"],new_rival=y["rival"]))
    o.out.mkdir(parents=True,exist_ok=True)
    for k,v in out.items():
        save(o.out/(k+".tsv"),v)


if __name__=="__main__":
    cli=argparse.ArgumentParser(description=__doc__)
    for arg in ("base","raw","out"):
        cli.add_argument(arg,type=Path)
    cli.add_argument("--merged",type=Path)
    run(cli.parse_args())
