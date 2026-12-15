"""Recreate the paired observations without delivering any deployment results."""
from pathlib import Path
import argparse
import runpy

ch = runpy.run_path(str(Path(__file__).resolve().with_name("choice.py")))


def lessons(back, study, location):
    location.mkdir(exist_ok=True, parents=True)
    prescribed = ch["samples"]()[24]
    scores = {(r["state"], r["task"], r["view"]): r for r in ch["table"](back / "decisions.tsv.xz")
              if r["task"] in prescribed and r["view"] in ("native", "archive")}
    bits = {(r["state"], r["task"]): int(r["bits"]) for r in ch["table"](study / "profiles.tsv.xz")
            if r["task"] in prescribed}
    for state in ch["STATES"]:
        with (location / (state + ".lessons")).open("w") as f:
            for i in prescribed:
                value = ch["gain"](scores[state, i, "native"], scores[state, i, "archive"])
                print(f"({bits[state, i] & 63} . {value})", file=f)


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    for name in ("back", "study", "location"):
        p.add_argument(name, type=Path)
    a = p.parse_args()
    lessons(a.back, a.study, a.location)
