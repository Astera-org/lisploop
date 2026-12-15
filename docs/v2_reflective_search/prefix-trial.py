"""Separate prefix pricing, competition, and doing without a prefix proposal."""
from argparse import ArgumentParser
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import runpy
import subprocess
import sys

D = Path(__file__).resolve().parent
S = runpy.run_path(str(D / "sketch-experiment.py"))
T = D / "results" / "requirements" / "typed"
read, write = S["read"], S["write"]
ARMS = ("series", "grid", "price", "parallel", "race")
METHODS = ("off", "select")


def frame(tree, out, inputs):
    """Make the common fresh conditions. Verify labels under the actual VM."""
    inputs.mkdir(parents=True, exist_ok=True)
    for filename, seed in (("old", 20261218), ("fresh", 20261230)):
        subprocess.run([sys.executable, "-I", D/"make-recurrences.py",
                        inputs/(filename+".sexp"), "--seed", str(seed)], check=True)
    with (out/"frames.tsv").open("x") as f:
        subprocess.run(["sbcl", "--script", D/"prefix-generate.lisp", inputs/"old.sexp",
                        inputs/"fresh.sexp", inputs/"chain.sexp"], cwd=tree/"v2", check=True, stdout=f)


def plans(transfer):
    if not transfer:
        for panel in ("chain", "fresh"):
            yield panel, ("generated", panel+".sexp", 0, 1, 5000000), None
        return
    for panel, (_, _, _) in S["PANELS"].items():
        for file in sorted((T/panel/"trials").glob("*.tsv")):
            count = len(list(file.parent.glob("*.tsv")))
            yield panel+"-"+file.stem, ("generated", panel+".sexp", file.stem, count, 5000000), file
    for suite in ("public/eclist", "public/lf250", "public/1darc", "x7-lifted"):
        for role in ("lib", "cold"):
            tag = Path(suite).name + "-" + role
            yield tag, ("public", suite, role, "all", 3000000), T/"public"/(tag+".tsv")


def run(tree, out, jobs, arms, transfer):
    inputs = out.parent / ("broad" if transfer else "special")
    out.mkdir(parents=True)
    if transfer:
        S["generate"](inputs, 20261218)
    else:
        frame(tree, out, inputs)

    def execute(spec):
        (panel, (kind, source, *args), ref), arm = spec
        if kind == "generated":
            source = inputs / source
        print(panel, arm, flush=True)
        target = out / arm / (panel + ".tsv")
        target.parent.mkdir(exist_ok=True)
        with target.open("x") as f:
            subprocess.run(["sbcl","--noinform","--dynamic-space-size","11000","--script",
                            D/"prefix-study.lisp",arm,kind,source,*map(str,args),*METHODS],
                           cwd=tree/"v2", check=True, stdout=f)
    with ThreadPoolExecutor(max_workers=jobs) as pool:
        list(pool.map(execute, [(plan, arm) for plan in plans(transfer)
                                for arm in arms if not transfer or arm != "series"]))


def compare(path, arms, transfer):
    panels = defaultdict(list)
    changes = []
    frames = {}
    if not transfer:
        for r in read(path/"frames.tsv"):
            frames[("fresh" if r["panel"]=="given" else r["panel"], r["id"])] = r
        assert len(frames) == 3 * 128
    for panel, (kind, *args, limit), ref in plans(transfer):
        variants = {}
        for arm in arms:
            if arm == "series" and ref:
                variants[arm] = [r for r in read(ref) if r["method"] in METHODS]
            else:
                variants[arm] = list(read(path / arm / (panel + ".tsv")))
        for batch in zip(*variants.values(), strict=True):
            base = batch[0]
            assert base["method"] in METHODS
            group = panel.rsplit("-",1)[0] if transfer and kind=="generated" else panel
            groups = ["all", kind, group]
            if not transfer:
                if base["suite"] == "trace":
                    groups.append("trace")
                else:
                    cond = frames[group, base["i"]]
                    groups += [group+"/last", group+"/"+cond["body"]]
                    if cond["body"] == "depends":
                        groups.append(group+("/false" if int(cond["false"]) else "/agrees"))
            for k in groups:
                panels[k,base["method"]].append(dict(zip(arms,batch)))
            for arm, row in zip(arms,batch):
                assert all(base[c]==row[c] for c in ("suite","dictionary","i","name","method"))
                assert 0 <= int(row["d-paid"]) <= int(row["work"]) <= min(limit, int(row["paid"]))
                assert row["verdict"]!="defect" and row["d-unverified"]=="0"
                if (row["verdict"],row["program"]) != (base["verdict"],base["program"]):
                    changes.append(dict(panel=group,arm=arm,suite=row["suite"],name=row["name"],i=row["i"],
                                        method=row["method"],before=base["verdict"],after=row["verdict"],
                                        saved=int(base["paid"])-int(row["paid"]),first=base["program"],
                                        program=row["program"]))
    summaries=[]
    for (group,m), rows in sorted(panels.items()):
        if group=="all":
            assert len(rows)==(4158 if transfer else 384)
        for a in ("series","grid"):
            for b in arms:
                yes = no = add = drop = saved = shared = common = changed = better = worse = 0
                cost = hits = wrong = total = trace = 0
                for row in rows:
                    l,r = row[a],row[b]
                    i,j = l["verdict"],r["verdict"]
                    yes += i!="sound" and j=="sound"
                    no += i=="sound" and j!="sound"
                    add += i!="impostor" and j=="impostor"
                    drop += i=="impostor" and j!="impostor"
                    hits += j=="sound"
                    wrong += j=="impostor"
                    delta = int(l["paid"])-int(r["paid"])
                    saved += delta
                    if i==j=="sound":
                        shared+=delta
                        common+=1
                        better += delta>0
                        worse += delta<0
                    cost+=int(r["paid"])
                    trace+=int(r["d-paid"])
                    changed+= (i,l["program"])!=(j,r["program"])
                    total+=1
                summaries.append(dict(group=group,method=m,base=a,arm=b,n=total,checked=hits,wrong=wrong,
                                      gained=yes,lost=no,added_wrong=add,removed_wrong=drop,
                                      paid=cost,saved=saved,shared=common,shared_saved=shared,cheaper=better,
                                      dearer=worse,changed=changed,refinement=trace))
    write(path/"totals.tsv",summaries)
    if changes:
        write(path/"changes.tsv",changes)


if __name__=="__main__":
    cli=ArgumentParser(description=__doc__)
    cli.add_argument("out",type=Path)
    cli.add_argument("--tree",type=Path)
    cli.add_argument("--jobs",type=int,default=3)
    cli.add_argument("--transfer",action="store_true")
    cli.add_argument("--limited",action="store_true",help="Only compare series, grid and race")
    opts=cli.parse_args()
    arms=("series","grid","race") if opts.limited else ARMS
    out=opts.out.resolve()
    if opts.tree:
        run(opts.tree.resolve(),out,opts.jobs,arms,opts.transfer)
    compare(out,arms,opts.transfer)
