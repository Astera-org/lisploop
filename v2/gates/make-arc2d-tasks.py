"""Convert Chollet's public ARC-AGI-1 JSON tasks into v2 (:seq (:seq :int)) 2D grid task files.

    python3 -I gates/make-arc2d-tasks.py ARC-DATA-DIR OUTPUT-SEXP

ARC-DATA-DIR is a directory of *.json files (e.g. fchollet/ARC-AGI/data/training, 400 tasks).
Each task's `train` examples become :rows and its `test` example(s) become :held-out.
Zero domain constants, hints, or annotations are added.
"""
import glob
import json
import os
import sys

sys.dont_write_bytecode = True


def lisp_grid(g):
    return "(" + " ".join("(" + " ".join(str(int(c)) for c in row) + ")" for row in g) + ")"


def main():
    src_dir, out_path = sys.argv[1], sys.argv[2]
    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    paths = sorted(glob.glob(os.path.join(src_dir, "*.json")))
    assert paths, f"No .json files found in {src_dir}"
    with open(out_path, "w") as out:
        for p in paths:
            tid = os.path.splitext(os.path.basename(p))[0]
            d = json.load(open(p))
            train = ["((%s) %s)" % (lisp_grid(e["input"]), lisp_grid(e["output"])) for e in d["train"]]
            test = ["((%s) %s)" % (lisp_grid(e["input"]), lisp_grid(e["output"])) for e in d["test"]]
            same_shape = all(
                len(e["input"]) == len(e["output"]) and len(e["input"][0]) == len(e["output"][0])
                for e in d["train"]
            )
            fam = "arc2d-same-dim" if same_shape else "arc2d-resize"
            out.write("(:name arc-%s :family %s\n" % (tid, fam))
            out.write("  :params ((x0 (:seq (:seq :int))))\n  :returns (:seq (:seq :int))\n")
            out.write("  :rows (%s)\n" % "\n     ".join(train))
            out.write("  :held-out (%s))\n" % "\n     ".join(test))
    print(f"Wrote {len(paths)} 2D ARC-AGI tasks -> {out_path}")


if __name__ == "__main__":
    main()
