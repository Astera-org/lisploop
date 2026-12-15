"""Independent development runs or table verification from the supplied records.

Pass the path of a folder containing the restored trees x5, comp1, etc.
The first-hour files come from the ordinary X5 run or its archived data.
Use --tables-only with the checked-in results directory for an offline check.
"""

from argparse import ArgumentParser
from concurrent.futures import ThreadPoolExecutor
from itertools import product
from pathlib import Path
import os
import lzma
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
ORDER = ("b1901", "b2919")
SETS = ("nomination", "repair", "partition", "stress", "forest", "composition", "cross", "tables",
        "order", "reuse", "unresolved", "fresh", "slack", "groups", "allocation", "rivals", "slices", "split",
        "horizon", "retrieve", "tariff", "retain", "capacity", "served", "checkout", "exchange", "conflicts", "rescue", "conditional", "opening", "confirmation", "switch", "veto", "veto-wide", "veto-more", "quantum")
CASES = {"calls1": 19, "calls2": 9, "calls3": 12, "calls4": 15,
         "cols2": 12, "cols3": 16, "cols4": 12, "cols5": 16}


def schedule(which, data, work):
    runs, tables = [], []
    root = work / "x5" / "v2/gates/results"

    def state(key):
        return root / key / "h01.sexp"

    def run(sub, prefix, tree, script, args=(), ext="tsv", cpu=None):
        cmd = ["sbcl", "--dynamic-space-size", "10000", "--script", HERE / (script + ".lisp"), *args]
        if cpu is not None:
            cmd = ["taskset", "--cpu-list", str(cpu)] + cmd
        out = data / sub / prefix
        runs.append((work / tree / "v2", list(map(str, cmd)), out.with_suffix("." + ext)))

    def summarize(sub, name, tool, *args):
        tables.append((data / sub / (name + ".txt"),
                       [sys.executable, "-I", HERE / (tool + ".py"), *args]))

    if which == "nomination":
        for tag, tree, banks, method in [("nom-nm3", "nm3", "separate", "refine"),
                                         ("nm4-joint", "nm4", "joint", "online"),
                                         ("nm4-separate", "nm4", "separate", "online")]:
            for seed, mode in product((4195, 6329, 7816), ("all", "used")):
                run("x5", f"{tag}-{seed}-{mode}", tree, "nomination", [seed, mode, banks, method], "sexp")
            summarize("x5", tag, "development", "nomination", data / "x5" / tag)
    if which == "repair":
        for tag, orders in [("gradedRepair", (1877, 6217)),
                            ("repair1", (4195, 6329, 7816, 4099, 7117, 8461))]:
            for seed, mode in product(orders, ("all", "repair")):
                run("x5", f"{tag}-{seed}-{mode}", tag, "nomination", [seed, mode, "joint", "online"], "sexp")
            summarize("x5", tag, "development", tag, data / "x5" / tag)
    if which == "order":
        for key, view in product(ORDER, ("active", "catalog", "archive")):
            run("forest", f"prior1-{key}-{view}", "repair1", "order-run", [state(key), view])
        summarize("forest", "prior1", "order", data / "forest/prior1")
    if which == "capacity":
        arms = ("library", "full", "packed", "packed-full", "both", "roots", "roots-only", "roots-stage",
                "used", "used-only", "used-stage")
        for model, panel, arm in product(ORDER + ("t1901", "t2919"), ("select", "serve", "new"), arms):
            training = work / "school-data/stream.sexp" if panel == "new" else "-"
            cap = 1_000_000 if panel == "select" else 5_000_000
            run(which, f"capacity-{model}-{panel}-{arm}", which, which,
                [state(model), int(model.startswith("t")), arm, cap, training])
        tables.append((data / which / "summary.tsv", [sys.executable, "-I", HERE / "capacity.py", data / which]))
    if which in ("switch", "veto", "veto-wide", "veto-more"):
        orders = (7816, 4099, 7117, 8461) if which == "veto-more" else (4195, 6329, 1877, 6217)
        for order in orders:
            if which == "veto-more":
                run(which, f"panels-{order}-both", "confirm", "panels", [order, "both", "unused"], "sexp")
            stem = "graded" if order in (1877, 6217) else ""
            if which == "switch":
                for panel in ("base", "both"):
                    run(which, f"panels-{order}-{panel}", stem + "confirm", "panels", [order, panel, "unused"], "sexp")
                run(which, f"switch-{order}-wide", stem + "confirm", which, [order, "wide", "unused"], "sexp")
            else:
                for arm in ("types", "words", "shuffle"):
                    key = "both" if which in ("veto-wide", "veto-more") else "unused"
                    run(which, f"veto-{order}-{arm}", stem + "filters", "veto", [order, arm, key], "sexp")
        command = [sys.executable, "-I", HERE / (which.split("-")[0] + ".py"), data / which]
        if which in ("veto-wide", "veto-more"):
            command += ["--panel", "both"]
        if which == "veto-more":
            command += ["--prior", data / which, "--others"]
        tables.append((data / which / "summary.tsv", command))
        if which == "switch":
            tables.append((data / which / "coverage.tsv", [sys.executable, "-I", HERE / "switch-control.py", data / which]))
    if which == "confirmation":
        for order, arm in product((4195, 6329, 1877, 6217), ("plain", "plain-check", "pairs", "pairs-check")):
            tree = "gradedconfirm" if order in (1877, 6217) else "confirm"
            run(which, f"{which}-{order}-{arm}", tree, which, [order, arm, "unused"], "sexp")
        tables.append((data / which / "summary.tsv", [sys.executable, "-I", HERE / "confirmation.py", data / which]))
    if which == "opening":
        for order, arm in product((7816, 4099, 7117, 8461), ("plain", "all", "trim")):
            run(which, f"{which}-{order}-base-{arm}", "served", which, [order, arm, "base"], "sexp")
        tables.append((data / which / "summary.tsv", [sys.executable, "-I", HERE / "opening.py", data / which]))
    if which in ("conflicts", "rescue", "conditional", "quantum"):
        for order in (4195, 6329, 1877, 6217):
            tree = "gradedserved" if order in (1877, 6217) else "served"
            if which == "quantum":
                for div in (4, 16, 64, 256):
                    run(which, f"{which}-{order}-{div}", tree.replace("served", which), which,
                        [order, div, "unused"], "sexp")
            elif which == "conflicts":
                for arm in ("plain", "roots", "wide"):
                    run(which, f"{which}-{order}-{arm}", tree, which, [order, arm, "unused"], "sexp")
            else:
                arms = ("trim", "all") if which == "rescue" else ("flat", "typed", "permute", "local")
                for panel, arm in product(("both", "base"), arms):
                    run(which, f"{which}-{order}-{panel}-{arm}", tree, which, [order, arm, panel], "sexp")
        file = data / which / "summary.tsv"
        tables.append((file, [sys.executable, "-I", HERE / (which + ".py"), data / which]))
        if which == "conflicts":
            tables.append((file.with_name("loss.tsv"), [*tables[-1][1], "--detail"]))
    if which in ("served", "checkout", "exchange"):
        tag = "served" if which == "served" else "tree15"
        script, variants = ("allocation", (1, 5)) if tag == "served" else (
            "chart-admission" if which == "checkout" else "exchange", (1, 3))
        for tree, orders in [("graded" + tag, (1877, 6217)), (tag, (4195, 6329, 7816, 4099, 7117, 8461))]:
            for order, view, variant in product(orders, ("only", "bank"), variants):
                args = [order, view, "live", variant * 1_000_000] if tag == "served" else [
                    variant, order, view, "live", 1_000_000]
                run(which, f"{which}-{order}-{view}-{variant}", tree, script, args, "sexp")
        tables.append((data / which / "summary.tsv", [sys.executable, "-I", HERE / (which + ".py"), data / which]))
    if which == "retain":
        for arm in ("base", "root", "keep", "apply", "root-keep", "root-keep-apply"):
            changes = [] if arm == "base" else arm.split("-")
            run(which, f"retain-{arm}", which, "forest-check", ["weighted", *changes], "txt")
            for model, bank, panel in product(ORDER, ("active", "roots"), ("early", "new")):
                corpus = "-" if panel == "early" else work / "school-data/stream.sexp"
                run(which, f"retain-{model}-{bank}-{panel}-{arm}", which, which,
                    [state(model), bank, corpus, *changes])
        tables.append((data / which / "summary.tsv", [sys.executable, "-I", HERE / "retain.py", data / which]))
    if which in ("retrieve", "tariff"):
        schedules = ["restart"] if which == "retrieve" else ["order", "weighted"]
        if which == "tariff":
            run(which, "weighted-graph", "tariff", "forest-check", ["weighted"], "txt")
        treatments = [("base", 1)] + list(product(("first", "random", "calls", "types", "outputs", "pairs"), (4, 2)))
        for model, bank, panel, (arm, scale), method in product(
                ORDER, ("active", "roots"), ("early", "new"), treatments, schedules):
            corpus = "-" if panel == "early" else work / "school-data/stream.sexp"
            stem, source = (("retrieve", "horizon") if method == "restart" else ("tariff-" + method, "tariff"))
            run(which, f"{stem}-{model}-{bank}-{panel}-{arm}-{scale}", source, "retrieve",
                [state(model), bank, arm, scale, corpus, method])
        tables.append((data / which / "summary.tsv", [sys.executable, "-I", HERE / (which + ".py"), data / which]))
    if which == "horizon":
        arms = ("base", "types", "label", "reverse", "distance", "screen")
        for model, grammar, size, mode in product(ORDER, ("active", "roots"), (5, 12), arms):
            run(which, f"horizon-{model}-{grammar}-{size}-{mode}", which, which,
                [state(model), grammar, mode, size, 1000000 if size == 5 else 1250000])
        tables.append((data / which / "summary.tsv", [sys.executable, "-I", HERE / "horizon.py", data / which]))
    if which == "reuse":
        scopes = ("both", "archive", "roots", "used", "shared", "random", "first", "recent")
        for key, view in product(ORDER, scopes):
            run("forest", f"reuse1-{key}-{view}", "repair1", "composition", [state(key), view, "online", 5000000])
        summarize("forest", "reuse1", "development", "reuse", data / "forest/reuse1")
    if which == "unresolved":
        for key, view in product(ORDER + ("t1901", "t2919"), ("active", "rebuild", "archive", "used", "roots")):
            run("forest", f"unresolved1-{key}-{view}", "unresolved1", "unresolved",
                [state(key), view, 96, "both" if key.startswith("t") else "off"])
        summarize("forest", "unresolved1", "unresolved", data / "forest/unresolved1")
    if which == "fresh":
        arms = ["active", "activepacked", "archive", "used", "roots", "plain"]
        for key, view in product(ORDER + ("t1901", "t2919"), arms):
            run("forest", f"gradedFresh-{key}-{view}", "gradedFresh", "unresolved",
                [state(key), view, 384, "both" if key.startswith("t") else "off", 5000000, "fresh"])
        prefix = data / "forest/gradedFresh"
        summarize("forest", "gradedFresh", "unresolved", prefix, "--arms", *arms, "--budget", "5000000",
                  "--count", "384")
        summarize("forest", "exposure", "exposure", prefix)
    if which == "rivals":
        for seed, tree in [(1877, "gradedPair"), (4195, "pair")]:
            for kind in ("off", "both"):
                run("x5", f"rivals-{seed}-{kind}", tree, "rivals", [seed, kind])
        summarize("x5", "rivals", "rivals", data / "x5")
    if which == "allocation":
        for tree, orders in [("gradedPair", (1877, 6217)), ("pair", (4195, 6329, 7816, 4099, 7117, 8461))]:
            for seed, view in product(orders, ("bank", "general")):
                run("x5", f"{tree}-{seed}-{view}", tree, "allocation", [seed, view], "sexp")
        summarize("x5", "allocation", "allocation", data / "x5")
    if which in ("slices", "split"):
        for tag, orders in [("gradedGroups", (1877, 6217)), ("groups", (4195, 6329, 7816, 4099, 7117, 8461))]:
            tree = ("graded" if tag.startswith("graded") else "") + ("slices" if which == "slices" else "split1")
            if which == "slices":
                for seed, mode in product(orders, ("regular", "exact", "doubling", "quarter")):
                    prior = HERE / "results/x5" / f"{tag}-{seed}-bank-same.sexp.xz"
                    run(which, f"slices-{seed}-{mode}", tree, "factor", [seed, mode, prior], "sexp")
            else:
                for seed, view, mode in product(orders, ("only", "bank"), ("live", "fresh")):
                    run(which, f"split1-{seed}-{view}-{mode}", tree, "allocation", [seed, view, mode], "sexp")
        tool = HERE / ("factor.py" if which == "slices" else "split.py")
        tables.append((data / which / "summary.tsv", [sys.executable, "-I", tool, data / which]))
    if which == "groups":
        for tree, orders in [("gradedGroups", (1877, 6217)), ("groups", (4195, 6329, 7816, 4099, 7117, 8461))]:
            for seed, bank, mode in product(orders, ("bank", "joint"), ("same", "one", "shuffle")):
                run("x5", f"{tree}-{seed}-{bank}-{mode}", tree, "groups", [seed, mode, bank], "sexp")
        summarize("x5", "groups", "groups", data / "x5")
    if which == "slack":
        for tree, orders in [("gradedSlack", (1877, 6217)), ("slack", (4195, 6329, 7816, 4099, 7117, 8461))]:
            for seed in orders:
                run("x5", f"{tree}-{seed}", tree, "slack", [seed])
                run("x5", f"examine-{seed}", tree, "examine", [seed], "sexp")
        summarize("x5", "slack", "slack", data / "x5")
    if which == "partition":
        for tag, tree, orders in [("part2", "gradedRepair", (1877, 6217)),
                                  ("part1", "repair1", (4195, 6329, 7816, 4099, 7117, 8461))]:
            for seed, mode in product(orders, ("typed", "permute")):
                run("x5", f"{tag}-{seed}-{mode}", tree, "partition", [seed, mode], "sexp")
            summarize("x5", tag, "partition", data / "x5" / tag, data / "x5" / tree)
    if which == "stress":
        for key, mode in product(("b2919", "t1901"), ("plain", "active", "explore")):
            run("x5", f"stress-{key}-h01-{mode}", "x5", "stress",
                [state(key), mode, 60, "both" if key.startswith("t") else "off"], "sexp")
        summarize("x5", "stress", "development", "stress", data / "x5/stress")
    if which == "forest":
        run("forest", "check", "x5", "forest-check", ext="txt")
        for tag, modes, views in [("f2", ["dense", "refine", "forest", "online"],
                                   ["witness", "active", "catalog", "archive"]),
                                  ("row1", ["refine", "online", "rotate", "small", "separate", "words"],
                                   ["active", "catalog"])]:
            for key, view, mode in product(ORDER, views, modes):
                run("forest", f"{tag}-{key}-{view}-{mode}", "x5", "forest-run",
                    [state(key), view, mode, 5, 1000000])
            summarize("forest", tag, "forest-table", data / "forest" / tag, "--modes", *modes, "--scopes", *views)
    if which == "composition":
        views = ["cold", "deployed", "both", "only", "catalog", "archive"]
        for count, (tag, tree) in enumerate((("comp1", "comp1"), ("comp2", "comp2"), ("pace1p", "pace1"))):
            modes = ["refine", "online"] + [[], ["separate"], ["separate", "step", "select"]][count]
            for key, view, mode in product(ORDER, views, modes):
                if view == "cold" and mode != "refine":
                    continue
                run("forest", f"{tag}-{key}-{view}-{mode}", tree, "composition",
                    [state(key), view, mode, 5000000])
            summarize("forest", tag, "development", "composition", data / "forest" / tag)
        summarize("forest", "stop1", "cutoff", data / "forest/comp1")
    if which == "cross":
        for tag, tree, extra, table in (("cross1", "comp2", [], "marg1"),
                                        ("pace1c", "pace1", ["step", "select"], "marg2")):
            modes = ["off", "refine", "online", "separate", *extra]
            for suite, schedule, mode in product(("x4", "lifted"), ("early", "wake"), modes):
                run("forest", f"{tag}-{suite}-{schedule}-{mode}", tree, "cross-bank", [suite, schedule, mode])
            summarize("forest", tag, "development", "cross", data / "forest" / tag)
            summarize("forest", table, "marginal", data / "forest" / tag, "online", *extra)
    if which == "tables":
        for tag, bits in CASES.items():
            order = product(("forward", "reverse"), ORDER, ("deployed", "both"))
            for i, (direction, key, view) in enumerate(order):
                cpus = sorted(os.sched_getaffinity(0))
                args = [state(key), view, bits, direction]
                if tag in ("cols4", "cols5"):
                    args.append("transpose")
                run("tables", f"{tag}-{key}-{view}-{direction}", tag[:-1] + "1", "table", args,
                    cpu=cpus[i % len(cpus)])
            summarize("tables", tag, "tables", data / "tables" / tag)
    return runs, tables


def main():
    cli = ArgumentParser(description=__doc__)
    cli.add_argument("folder", type=Path, help="Folder containing the forest, x5 and tables records")
    cli.add_argument("sets", choices=SETS, nargs="+")
    cli.add_argument("--work", type=Path, help="Root of restored snapshots")
    cli.add_argument("--jobs", type=int, default=4)
    cli.add_argument("--tables-only", action="store_true")
    args = cli.parse_args()
    if not (args.work or args.tables_only) or args.jobs <= 0:
        cli.error("Supply --work for full runs, and a positive number of jobs.")
    work = (args.work or Path.cwd()).resolve()
    folder = args.folder.resolve()

    def worker(job):
        here, cmd, path = job
        path.parent.mkdir(exist_ok=True, parents=True)
        env = dict(os.environ, FOREST_LISP=str(work / "comp1/v2/forest.lisp"))
        with path.open("x") as out, path.with_suffix(".log").open("x") as err, tempfile.TemporaryDirectory() as tmp:
            if cmd[-1].endswith(".sexp.xz"):
                before = Path(tmp) / "prior.sexp"
                before.write_bytes(lzma.decompress(Path(cmd[-1]).read_bytes()))
                cmd = [*cmd[:-1], before]
            subprocess.run(cmd, cwd=here, env=env, stdout=out, stderr=err, check=True)

    for experiment in args.sets:
        runs, tables = schedule(experiment, folder, work)
        if not args.tables_only:
            with ThreadPoolExecutor(max_workers=args.jobs) as pool:
                list(pool.map(worker, runs))
        for report, cmd in tables:
            result = subprocess.check_output(cmd)
            if args.tables_only:
                if result != report.read_bytes():
                    raise ValueError(f"Summary has changed for {report}")
                print("Verified", report.name)
            else:
                report.write_bytes(result)
                print("Wrote", report)


if __name__ == "__main__":
    main()
