"""Cross changes of access to the two search grammars in one X5 run."""
import argparse
import itertools
import runpy
import subprocess
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from tempfile import TemporaryDirectory

D = Path(__file__).resolve().parent
helper = runpy.run_path(str(D / "demand-service.py"))
read, write = helper["inspect"], helper["write"]
times = {"cpu","seconds","allocated","restore-seconds","prepare-seconds"}
ends = ("h01","h10")
models = [(h,m) for h in ends for m in ("full","library")] + [("h10","no-words")]
panels = ("transfer","validation")


def fixed(rows):
    return [{k:v for k,v in r.items() if k not in times} for r in rows]


def run_all(kernel, out, jobs, name):
    out.mkdir(parents=True)
    with TemporaryDirectory() as temp:
        temp = Path(temp)
        # Reuse the original scoring definitions without invoking its command line.
        source = kernel/"gates"/"x5-score.lisp"
        script = temp/"controls.lisp"
        header, separator, _ = source.read_text().partition("(destructuring-bind (file digest dir arm-name")
        assert separator
        script.write_text(header.replace("*load-truename*", '#p"gates/x5-score.lisp"')
                          + (D/"roles.lisp").read_text())
        root = kernel/"gates"/"results"/name
        def run(item):
            (base, arm), general, witness, panel = item
            label = "-".join([panel, base, general, witness, arm])
            dest = temp/label
            dest.mkdir()
            print(label,flush=True)
            paths = [root/(h+".sexp") for h in (base,general,witness)]
            subprocess.run(["sbcl","--noinform","--dynamic-space-size","13000","--script",
                            script,*paths,arm,panel,str(dest)+"/"],cwd=kernel,check=True)
            data = fixed(read(dest/"tasks.tsv"))
            setup, = fixed(read(dest/"setup.tsv"))
            if base==general==witness and panel=="transfer":
                original = root/"score"/base/arm
                assert fixed(read(original/"tasks.tsv")) == data, label
                assert fixed(read(original/"setup.tsv"))[0]["names"]==setup["names"], label
            write(out/(label+".tsv"),data)
            return dict(label=label, panel=panel, base=base, arm=arm, general=general,
                        witness=witness, **setup)
        assignments = itertools.product(models, ends, ends, panels)
        with ThreadPoolExecutor(max_workers=jobs) as workers:
            write(out/"access.tsv",list(workers.map(run,assignments)))


def cost(r):
    return int(r["search"])+int(r["verification"])


def stats(summary, root, control, data):
    assert len(data)==len(control)==(480 if summary["panel"]=="transfer" else 192)
    assert len(set(r["task"] for r in data)) == len(data)
    assert all(0<=int(r["search"])<=5000000 and r["verdict"] in ("checked","wrong","miss") for r in data)
    assert all(a["task"]==b["task"] for a,b in zip(control,data))
    return dict(**{k:v for k,v in summary.items() if k not in ("names","removed")},
                relative=root,
                n=len(data), right=sum(r["verdict"]=="checked" for r in data),
                wrong=sum(r["verdict"]=="wrong" for r in data), paid=sum(map(cost,data)),
                gains=sum(b["verdict"]=="checked"!=a["verdict"] for a,b in zip(control,data)),
                losses=sum(a["verdict"]=="checked"!=b["verdict"] for a,b in zip(control,data)),
                changed=sum(a["program"]!=b["program"] for a,b in zip(control,data)),
                saved=sum(map(cost,control))-sum(map(cost,data)))


def report(out):
    rows = read(out/"access.tsv")
    assert len(set(r["label"] for r in rows))==len(rows)==40
    total=[]
    for r in rows:
        data = read(out/(r["label"]+".tsv"))
        refs = [("first", "h01-h01-h01-full"),
                ("same",r["base"]+"-h01-h01-"+r["arm"])]
        for name, control in refs:
            total.append(stats(r,name,read(out/(r["panel"]+"-"+control+".tsv")),data))
    write(out/"comparison.tsv", total)


if __name__=="__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("out",type=Path)
    p.add_argument("--tree",type=Path,help="Restored replica tree with extracted runs")
    p.add_argument("--name",default="p5581")
    p.add_argument("--jobs",type=int,default=3)
    o=p.parse_args()
    if o.tree:
        run_all(o.tree.resolve()/"v2",o.out,o.jobs,o.name)
    report(o.out)
