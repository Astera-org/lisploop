"""Pair fresh search with one refinement step reusing the surviving fit."""
import argparse
import csv
import lzma
from collections import defaultdict
from pathlib import Path
import runpy

GATE = runpy.run_path(str(Path(__file__).with_name("cegis.py")))


def gate(prefix, panel, n, mode, arm):
    raw = GATE["load"](f"{prefix}-{panel}-{n}-{mode}-{arm}")
    GATE["verify"](raw, panel, mode, n)
    for row in raw:
        assert row[":reuse"] == ("t" if arm == "reuse" else ())
        sound = row[":wide"] == row[":held"] == ":checked"
        wrong = ":wrong" in (row[":held"], row[":wide"])
        yield dict(key=row[":name"], verdict="sound" if sound else "wrong" if wrong else row[":status"],
                   winner=row[":winner"], program=row[":program"], charged=row[":work"],
                   oracle=row[":oracle"], rounds=row[":rounds"], added=row[":added"], judge=row[":judge"])


def arrays(results, folder):
    groups = defaultdict(list)
    with lzma.open(results / folder / "arrays.tsv.xz", "rt") as f:
        for r in csv.DictReader(f, delimiter="\t"):
            assert r["mode"] == "batch"
            groups[r["task"], r["view"]].append(r)
    return groups


def pair(panel, cap, given, mode, base, reuse, refinement=True):
    # The array logs give counts only. The non-grid records retain the indices as well.
    assert len({r["key"] for r in base}) == len(base)
    assert [r["key"] for r in base] == [r["key"] for r in reuse]
    assert all(int(r["search" if r.get("mode") == "blind" else "charged"]) <= cap for r in base + reuse)
    assert not refinement or not any(r["winner"] in ("reconsider", ":reconsider") for r in base)
    result = dict(panel=panel, cap=cap, given=given, mode=mode, tasks=len(base))
    for label in ("sound", "wrong"):
        a, b = [{r["key"] for r in rows if r["verdict"] == label} for rows in (base, reuse)]
        result.update({label + "_fresh": len(a), label + "_reuse": len(b),
                       label + "_new": len(b-a), label + "_lost": len(a-b)})
    for label in ("verdict", "program", "rounds", "added"):
        result["changed_" + label] = sum(x[label] != y[label] for x, y in zip(base, reuse))
    for method, rows in (("fresh", base), ("reuse", reuse)):
        for field in ("rounds", "added", "charged", "oracle", "judge"):
            result[field + "_" + method] = sum(len(r[field]) if isinstance(r[field], tuple)
                                               else int(r[field]) for r in rows)
        result["common_" + method] = sum(int(r["charged"]) for r, x, y in zip(rows, base, reuse)
                                         if x["verdict"] == y["verdict"] == "sound")
    result["reconsider"] = sum(r["winner"] in ("reconsider", ":reconsider") for r in reuse)
    result["cheaper"] = sum(int(r["charged"]) < int(b["charged"]) for b, r in zip(base, reuse))
    result["dearer"] = sum(int(r["charged"]) > int(b["charged"]) for b, r in zip(base, reuse))
    return result


def compare_releases(results):
    # Did the integrated schedule reproduce the experiment? Every
    # deterministic field should agree after renaming the two modes.
    for size, release in ((2, "carry"), (20, "carry20")):
        control = arrays(results, release)
        integrated = arrays(results, f"coupled1-{size}-batch")
        for (task, method), rows in integrated.items():
            name = method.replace("factor-coupled", "factor-ranked")
            assert rows == [dict(r, view=method) for r in control[task, name]]
    current = arrays(results, "coupled2-20-batch")
    for mode in ("factor-coupled", "factor-coupled-carry"):
        yield pair("shifted", 20_000_000, "", "empty-" + mode, integrated["shifted", mode],
                   current["shifted", mode], False)
    with (results / "coupled1-20-batch/ambiguity.tsv").open() as stream:
        rivals = list(csv.reader(stream, delimiter="\t"))
    original = [r for r in integrated["shifted", "factor-coupled-carry"] if r["verdict"] == "underdetermined"]
    for fields, row in zip(rivals, original, strict=True):
        assert len(fields) == 18 and "-".join(fields[:5]) == row["key"]
        assert row["rounds"] == fields[5] and 0 <= int(fields[6]) < 200
        assert fields[16] == row["program"] and fields[17] != fields[16]
        assert 0 < sum(map(int, fields[7:11])) <= 200
        assert fields[11:16] == ["nil", "0", "0", "0", "0"]
    print(len(rivals), "pairs, defined disagreement on", sum(int(r[7]) > 0 for r in rivals),
          "tasks, differences involving a fault on", sum(any(map(int, r[8:11])) for r in rivals))
    for run in ("blind", "batch"):
        # Compare across versions on the same task, not different
        # observation counts on a single version.
        old, new = [], []
        for rows, version in ((old, 1), (new, 2)):
            with lzma.open(results / f"vanishing{version}-2-{run}/arrays.tsv.xz", "rt") as stream:
                rows.extend(csv.DictReader(stream, delimiter="\t"))
        for arm in dict.fromkeys(r["view"] for r in old):
            for action in ("all", "even", "odd", "repeat"):
                def select(rows):
                    return [r for r in rows if r["view"] == arm and
                            (action == "all" or r["key"].split("-")[2] == action)]
                a, b = select(old), select(new)
                assert len(a) == (192 if action == "all" else 64)
                yield pair("vanishing-" + action, 2_000_000, 12, run + "-" + arm, a, b, False)


def compare(results, prefix):
    for release, cap in (("carry", 2_000_000), ("carry20", 20_000_000)):
        data = arrays(results, release)
        for task, name in data:
            if not name.endswith("-carry"):
                yield pair(task, cap, "", name, data[task, name], data[task, name+"-carry"])
    for panel in ("catalog", "stream"):
        for n in (3, 5, 10):
            for mode in ("counterexample", "batch"):
                yield pair(panel, 5_000_000, n, mode,
                           *[list(gate(prefix, panel, n, mode, arm)) for arm in ("fresh", "reuse")])


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("results", type=Path)
    cli.add_argument("output", type=Path)
    cli.add_argument("--prefix", type=Path)
    args = cli.parse_args()
    entries = list(compare_releases(args.results)) + list(compare(args.results, args.prefix or (args.results / "carry/carry2")))
    with args.output.open("w") as f:
        out = csv.DictWriter(f, list(entries[0]), delimiter="\t", lineterminator="\n")
        out.writeheader()
        out.writerows(entries)
