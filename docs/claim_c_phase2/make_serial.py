#!/usr/bin/env python3
"""Generate Suite C4/B2 `serial.sexp` (80 tasks: 40 serial bottleneck + 40 diamond shared-wire).
32 given rows and 200 held-out rows per task (Section 4.1 Rule 4).
Each task also records `:z-rows` and `:z-held` so the harness can evaluate:
  (i)   Phase 1 floor (*max-chart-size* = 2)
  (ii)  Phase 2 unified chart-route (*max-chart-size* = 4)
  (iii) Oracle ceiling (true scalar bottleneck Z supplied directly).
"""
import os
import pathlib
import random
import sys

ROOT = pathlib.Path("/home/tlh24/lisploop")
sys.path.insert(0, str(ROOT / "v2/gates"))
import seqlib  # noqa: E402


def library_names():
    names = []
    for line in (ROOT / "v2/gates/library.sexp").read_text().splitlines():
        if line.startswith("(:name "):
            names.append(line.split()[1])
    return names


def fmt_list(xs):
    return "(" + " ".join(str(v) for v in xs) + ")"


def sample_bottlenecks(rng, names, want_count):
    # Unary L->L and L->I ops in scope
    l2l = [n for n in names if seqlib.OPSIG[n] == ((seqlib.L,), seqlib.L)]
    l2i = [n for n in ("count_pos", "count_even", "len") if n in names]
    out, seen = [], set()
    while len(out) < want_count:
        depth = 2 if len(out) % 2 == 0 else 3
        t = "xs"
        for _ in range(depth - 1):
            t = (rng.choice(l2l), t)
        t = (rng.choice(l2i), t)
        s = seqlib.term_str(t)
        if s in seen:
            continue
        probe = seqlib.make_inputs(rng, ["xs"], rows=32)
        zcol = seqlib.eval_term(t, probe)
        uniq = set(zcol)
        if 3 <= len(uniq) <= 9 and min(zcol) >= 0 and max(zcol) <= 10:
            seen.add(s)
            out.append(t)
    return out


SERIAL_OUTERS = [
    ("tabulate(3, i -> Z + i)", lambda z: tuple(z + i for i in range(3))),
    ("tabulate(4, i -> Z - i)", lambda z: tuple(z - i for i in range(4))),
    ("tabulate(4, i -> (i + 1) * Z)", lambda z: tuple((i + 1) * z for i in range(4))),
    ("tabulate(3, i -> 2 * Z + i)", lambda z: tuple(2 * z + i for i in range(3))),
    ("tabulate(3, i -> Z * Z + i)", lambda z: tuple(z * z + i for i in range(3))),
]

DIAMOND_OUTERS = [
    ("tabulate(Z + 1, i -> Z - i)", lambda z: tuple(z - i for i in range(z + 1))),
    ("tabulate(Z + 1, i -> Z + i)", lambda z: tuple(z + i for i in range(z + 1))),
    ("tabulate(Z + 1, i -> (i + 1) * Z)", lambda z: tuple((i + 1) * z for i in range(z + 1))),
    ("tabulate(Z + 1, i -> 2 * Z - i)", lambda z: tuple(2 * z - i for i in range(z + 1))),
]


def main():
    out_dir = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else ROOT / "docs/claim_c_phase2/data")
    out_dir.mkdir(parents=True, exist_ok=True)
    rng = random.Random(20261208)
    names = library_names()
    z_terms = sample_bottlenecks(rng, names, 80)

    with open(out_dir / "serial.sexp", "w") as out:
        out.write(";;; Suite B2/C4 serial & diamond sufficient-statistic bottleneck benchmark (80 tasks, 32/200 rows).\n")
        for idx, zt in enumerate(z_terms):
            kind = "serial" if idx < 40 else "diamond"
            outers = SERIAL_OUTERS if kind == "serial" else DIAMOND_OUTERS
            odesc, ofn = outers[idx % len(outers)]
            while True:
                env_g = seqlib.make_inputs(rng, ["xs"], rows=32)
                env_h = seqlib.make_inputs(rng, ["xs"], rows=200)
                zg = seqlib.eval_term(zt, env_g)
                zh = seqlib.eval_term(zt, env_h)
                if 3 <= len(set(zg)) <= 10 and all(z >= 0 for z in zg + zh):
                    yg = [ofn(z) for z in zg]
                    yh = [ofn(z) for z in zh]
                    if len(set(yg)) >= 3 and any(len(y) > 0 for y in yg):
                        break
            tname = f"{kind}-{idx:02d}"
            made = f"{odesc} where Z = {seqlib.term_str(zt)}"
            uses = " ".join(seqlib.term_ops(zt))
            out.write(f'(:name {tname} :family {kind} :made-from "{made}" :uses ({uses})\n')
            out.write("  :params ((xs (:seq :int))) :returns (:seq :int)\n")
            out.write("  :rows (" + "\n         ".join(
                f"(({fmt_list(env_g['xs'][r])}) {fmt_list(yg[r])})" for r in range(32)) + ")\n")
            out.write("  :held-out (" + "\n             ".join(
                f"(({fmt_list(env_h['xs'][r])}) {fmt_list(yh[r])})" for r in range(200)) + ")\n")
            out.write("  :z-rows (" + " ".join(f"(({zg[r]}) {fmt_list(yg[r])})" for r in range(32)) + ")\n")
            out.write("  :z-held (" + " ".join(f"(({zh[r]}) {fmt_list(yh[r])})" for r in range(200)) + "))\n")
    print(f"Wrote 80 tasks (40 serial + 40 diamond, 32 given / 200 held-out) to {out_dir / 'serial.sexp'}")


if __name__ == "__main__":
    main()
