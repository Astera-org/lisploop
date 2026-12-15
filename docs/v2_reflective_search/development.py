"""Report all tasks in composition, nomination and stress experiments.

Use as development.py composition /tmp/comp1 (or nomination /tmp/nom-nm3
or stress /tmp/stress). Names of task files have the same format in results.
"""

from argparse import ArgumentParser
from collections import Counter
import csv
import lzma
from pathlib import Path
import re


def open_file(file):
    p = Path(file)
    return p.open() if p.exists() else lzma.open(file + ".xz", "rt")


def comparison(base, arm):
    assert len(arm) == len(base)
    gains = sum(b == 1 and a != 1 for a, b in zip(base, arm))
    losses = sum(b != 1 and a == 1 for a, b in zip(base, arm))
    return arm.count(1), arm.count(-1), "+" + str(gains), "-" + str(losses)


def existing(prefix, candidates):
    return [mode for mode in candidates
            if Path(f"{prefix}-{mode}.tsv").is_file() or Path(f"{prefix}-{mode}.tsv.xz").is_file()]


def composition(prefix):
    def rows(order, scope, mode):
        with open_file(f"{prefix}-{order}-{scope}-{mode}.tsv") as f:
            data = list(csv.DictReader(f, delimiter="\t"))
        assert [int(r["id"]) for r in data] == list(range(192))
        return data

    def codes(data):
        return [int(r["checked"]) for r in data]

    print("Gains and losses relative to cold, then relative to rebuilding the bank in the same scope.")
    print("order scope arm checked wrong +cold -cold +refine -refine search paid judge cpu "
          "witness_checked cutoff witness_cells links calls")
    for order in ("b1901", "b2919"):
        baseline = codes(rows(order, "cold", "refine"))
        for scope in ("cold", "deployed", "both", "only", "catalog", "archive"):
            ref = codes(rows(order, scope, "refine"))
            choices = existing(f"{prefix}-{order}-{scope}", ("refine", "online", "separate", "step", "select"))
            assert "refine" in choices and ("online" in choices) == (scope != "cold")
            for mode in choices:
                data = rows(order, scope, mode)
                arm = codes(data)
                wins = sum(r["route"] == "witness" and r["checked"] == "1" for r in data)
                def cost(key):
                    return sum(int(r[key]) for r in data)
                print(order, scope, mode, *comparison(baseline, arm), *comparison(ref, arm)[2:],
                      cost("search"), cost("paid"), cost("judge"), f'{cost("cpu-us")/1e6:.2f}',
                      wins, cost("cutoff"), cost("witness"), cost("links"), cost("calls"))


def cross(prefix):
    print("Transitions relative to off with the same library, task and wake setting.")
    print("suite scheduler bank right wrong gained lost search paid judge cpu total_with_setup "
          "witness_right witness_cost attached")
    for suite, n in (("x4", 339), ("lifted", 120)):
        for scheduler in ("early", "wake"):
            modes = existing(f"{prefix}-{suite}-{scheduler}", ("off", "refine", "online", "separate", "step", "select"))
            assert modes[:4] == ["off", "refine", "online", "separate"]
            for mode in modes:
                name = f"{prefix}-{suite}-{scheduler}-{mode}"
                with open_file(name + ".log") as f:
                    setup = int(f.read().strip())
                with open_file(name + ".tsv") as f:
                    data = list(csv.DictReader(f, delimiter="\t"))
                ids = [r["id"] for r in data]
                assert len(ids) == len(set(ids)) == n
                arm = [int(r["checked"]) for r in data]
                if mode == "off":
                    base, keys = arm, ids
                assert keys == ids
                def cost(key):
                    return sum(int(r[key]) for r in data)
                assert (cost("tries") == 0) == (mode == "off")
                assert (cost("wake") == 0) == (scheduler == "early")
                print(suite, scheduler, mode, *comparison(base, arm), cost("search"), cost("paid"),
                      cost("judge"), f'{cost("cpu-us") / 1e6:.2f}', setup + cost("paid"),
                      sum(r["route"] == "witness" and r["checked"] == "1" for r in data),
                      cost("witness"), cost("wake"))


def numeric(line, name):
    return int(re.search(rf":{name} (\d+)\b", line).group(1))


def reuse(prefix):
    print("Gains and losses relative to the deployed union. Reading names is charged separately.")
    print("order witness checked wrong gain loss paid judge common ratio witness_right cutoff "
          "witness_cells cpu selection proposed closed eligible")
    for key in ("b1901", "b2919"):
        for scope in ("both", "archive", "roots", "used", "shared", "first", "recent", "random"):
            name = f"{prefix}-{key}-{scope}"
            with open_file(name + ".tsv") as f:
                data = list(csv.DictReader(f, delimiter="\t"))
            assert [int(r["id"]) for r in data] == list(range(192))
            with open_file(name + ".log") as f:
                meta = f.read().strip().split()
            if scope not in ("both", "archive"):
                assert len(meta) == 5 and int(meta[2]) == len(set(meta[-1].split(",")))
            arm = [int(r["checked"]) for r in data]
            if scope == "both":
                ref, start = arm, data
            common = [i for i, y in enumerate(arm) if ref[i] == y == 1]
            def cost(k):
                return sum(int(r[k]) for r in data)
            def mutual(rows):
                return sum(int(rows[i]["search"]) for i in common)
            wins = sum(int(r["checked"]) == 1 and r["route"] == "witness" for r in data)
            print(key, scope, *comparison(ref, arm), cost("paid"), cost("judge"), len(common),
                  round(mutual(start) / mutual(data), 3), wins, cost("cutoff"),
                  cost("witness"), round(cost("cpu-us") / 1e6, 3), *(meta[:4] or ["-"] * 4))


def nomination(prefix, orders=(4195, 6329, 7816), alternate="used"):
    print("Gains and losses relative to full ablation.")
    print("order scope general witness rechecked vetting agenda paid_trials stream_right stream_wrong "
          "gained lost stream_search stream_paid" + (" probes" if alternate == "repair" else ""))
    for order in orders:
        for mode in ("all", alternate):
            with open_file(f"{prefix}-{order}-{mode}.sexp") as f:
                lines = f.readlines()
            banks = ("both",) if ":channel :both " in lines[1] else ("general", "witness")
            start = 1 + 2 * len(banks)
            samples = start + 1 + len(banks)
            assert len(lines) == samples + 193
            tx, final = lines[start], lines[-1]
            assert tx.startswith("(:transactions") and final.startswith("(:stream")
            assert numeric(lines[0], "seed") == order
            assert [numeric(line, "id") for line in lines[samples:-1]] == list(range(61, 253))
            counts = []
            for i, channel in enumerate(banks):
                confirm = lines[start + 1 + i]
                assert confirm.startswith(f"(:recheck :{channel} ")
                names = lines[2+2*i].split(":admitted ")[1].split(":retired")[0]
                assert numeric(confirm, "admitted") == names.count("disc")
                counts.append(numeric(confirm, "admitted"))
            states = {"checked": 1, "wrong": -1, "miss": 0}
            codes = [states[line.split(":result :")[1].split()[0]] for line in lines[samples:-1]]
            assert (codes.count(1), codes.count(-1)) == (numeric(final, "right"), numeric(final, "wrong"))
            assert sum(numeric(line, "work") for line in lines[samples:-1]) == numeric(final, "search")
            if mode == "all":
                ref = codes
            if len(banks) == 1:
                counts *= 2
            probes = []
            if alternate == "repair":
                probes.append(numeric(tx, "probes"))
                assert 0 <= probes[0] <= (64 if mode == "repair" else 0)
            print(order, mode, *counts, sum(numeric(line, "work") for line in lines[start+1:samples]),
                  numeric(tx, "vetting"), numeric(tx, "work"), numeric(tx, "trials"),
                  *comparison(ref, codes), numeric(final, "search"), numeric(final, "work"), *probes)


def stress(prefix):
    print("Training-side finite oracle results on 60 initially unresolved cases.")
    print("order mode paid wall checked unique gained_over_plain lost_from_plain outcomes routes")
    for order in ("b2919", "t1901"):
        batch = {}
        for arm in ("plain", "active", "explore"):
            with open_file(f"{prefix}-{order}-h01-{arm}.sexp") as f:
                batch[arm] = f.readlines()
            assert len(batch[arm]) == 60
        ids = [numeric(row, "case") for row in batch["plain"]]
        wins = {arm: {numeric(row, "case") for row in lines if ":status :consistent " in row}
                for arm, lines in batch.items()}
        for arm, lines in batch.items():
            assert [numeric(row, "case") for row in lines] == ids
            seconds = sum(float(row.split(":seconds ")[1].split()[0].replace("d", "e")) for row in lines)
            status = Counter(row.split(":status :")[1].split()[0] for row in lines)
            by_route = Counter(row.split(":winner ")[1].split()[0] for row in lines
                               if ":status :consistent " in row)
            unique = wins[arm].difference(*(v for k, v in wins.items() if k != arm))
            print(order, arm, sum(numeric(row, "work") for row in lines), f"{seconds:.1f}", len(wins[arm]),
                  len(unique), len(wins[arm] - wins["plain"]), len(wins["plain"] - wins[arm]),
                  dict(status), dict(by_route))


if __name__ == "__main__":
    run = {"nomination": nomination, "composition": composition, "stress": stress, "cross": cross, "reuse": reuse,
           "gradedRepair": lambda p: nomination(p, (1877, 6217), "repair"),
           "repair1": lambda p: nomination(p, (4195, 6329, 7816, 4099, 7117, 8461), "repair")}
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("experiment", choices=run)
    parser.add_argument("prefix")
    args = parser.parse_args()
    run[args.experiment](args.prefix)
