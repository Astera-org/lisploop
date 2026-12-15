"""Generate a separate finite demonstration table per task from the teacher.
The only interaction with judge data during sampling is to exclude its inputs.
"""
from collections import Counter
from pathlib import Path
import argparse
import runpy
from random import Random

D = Path(__file__).resolve().parent
PANELS = runpy.run_path(str(D / "sketch-experiment.py"))["PANELS"]


def task_rows(gen, panel, task, rng, stats):
    kind = task.get(":kind", task.get(":case"))
    paired = panel == "pairs"
    output = (":call",":fold",":each").index(kind) if paired else int(kind==":trace")
    def evaluate(row):
        xs = row[0]
        if paired:
            return gen["evaluate"](task[":left"],task[":right"],row)[output]
        init = task[":start"]
        if isinstance(init,tuple):
            assert init[:2] == ("at","xs")
            init = xs[init[2]]
        if panel=="recurrences":
            return gen["step"](task[":body"],init,xs)[output]
        return gen["execute"](task[":body"],init,xs,set())[output]

    used = {row[0] for key in (":rows", ":test", ":wide") for row,_ in task[key]}
    # Exercise the interpreter separately on the public training rows.
    for row, y in task[":rows"]:
        assert evaluate(row)==y
    result = []
    while len(result)<32:
        xs = tuple(rng.randint(-9,9) for _ in range(rng.randint(2,10)))
        if xs in used:
            stats["duplicate"] += 1
            continue
        used.add(xs)
        row = (xs,rng.randint(-9,9)) if paired else (xs,)
        try:
            answer = evaluate(row)
        except (IndexError, OverflowError, ZeroDivisionError):
            stats["undefined"] += 1
            continue
        result.append((row,answer))
        stats["kept"] += 1
    return tuple(result)


def generate(out, seed, extra, compare=None):
    out.mkdir(parents=True)
    print("panel\tkept\tduplicate\tundefined")
    for i,(panel,(module,n,suites)) in enumerate(PANELS.items()):
        gen = runpy.run_path(str(D / ("make-"+module+".py")))
        tasks = gen.get("tasks", gen.get("problems"))
        render = gen["render"]
        stats, rng = Counter(), Random(extra+i)
        original = []
        with (out/(panel+".sexp")).open("x") as f:
            for form in tasks(seed+i):
                original.append(render(form))
                data = dict(zip(form[::2],form[1::2],strict=True))
                oracle = task_rows(gen,panel,data,rng,stats)
                clean = tuple(z for key in (":id",":kind",":case",":rows",":test",":wide")
                              if key in data for z in (key, data[key]))
                print(render(clean+(":oracle",oracle)), file=f)
        assert len(original)==n*len(suites)
        if compare:
            assert original==(compare/(panel+".sexp")).read_text().splitlines()
        print(panel, stats["kept"], stats["duplicate"], stats["undefined"], sep="\t")


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("out",type=Path)
    p.add_argument("--seed",type=int,default=20270104)
    p.add_argument("--extra",type=int,default=20270118)
    p.add_argument("--compare",type=Path)
    args=p.parse_args()
    generate(**vars(args))
