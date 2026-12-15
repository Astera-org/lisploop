"""Check the programs and charges after moving the chosen option into v2."""
from pathlib import Path
import argparse
import lzma
import runpy

api = runpy.run_path(str(Path(__file__).with_name("scheme-summary.py")))


def panel(path, control):
    data = [r for r in api["comparable"](path) if r["control"] == control]
    with lzma.open(path / "setup.txt.xz", "rt") as stream:
        setup = [line.split("\t", 1)[1] for line in stream if line.startswith(control + "\t")]
    assert setup and data
    return [{k: v for k, v in r.items() if k != "control"} for r in data], setup


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("prototype", type=Path)
    p.add_argument("installed", type=Path)
    a = p.parse_args()
    rows, setup = panel(a.prototype, "columns")
    second, trace = panel(a.installed, "live")
    assert rows == second and setup == trace
    print(f"{len(rows)} runs, {len(setup)} acquisition/activation records. All non-clock fields agree.")
