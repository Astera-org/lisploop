"""Verify the recorded restart boundary and count replayed work.

'capture' is a maintainer step on a copy made before --resume.
Run 'verify' on an unpacked X5 run and the matching recovery file.
Only complete events in the discarded tail have exact work counters.
"""

import argparse
from hashlib import sha256
import io
from pathlib import Path
import re
import tarfile


def capture(out, copy, log, resumed=None):
    state = (copy / "state.sexp").read_bytes()
    end = int(state.splitlines()[-1].split()[3])
    with (copy / "events.sexp").open("rb") as f:
        f.seek(end)
        tail = f.read()
    with log.open() as f:
        lines = f.readlines()
    pieces = [("state", state), ("tail", tail)]
    if resumed:
        # Preserve the diagnostics even when the process died during GC.
        n = max(i for i, s in enumerate(lines) if s.startswith("seed ")) + 1
        pieces.append(("failure", "".join(lines[n:]).encode()))
        pieces.append(("process", (copy / "process.jsonl").read_bytes()))
        lines = lines[:n] + resumed.read_text().splitlines(keepends=True)[:2]
    else:
        n = len((copy / (copy.name + ".log")).read_text().splitlines())
    pieces.append(("startup", "".join(lines[:n + 2]).encode()))
    with tarfile.open(out, "x:xz") as t:
        for key, data in pieces:
            m = tarfile.TarInfo(key)
            m.size = len(data)
            t.addfile(m, io.BytesIO(data))


def logical(row):
    stable = re.sub(rb" :new-time \S+ :cpu \S+ :wall \S+ :work", b" :work", row)
    return re.sub(rb" :allocated \d+ :dynamic \d+\)$", b")", stable)


def verify(source, run):
    with tarfile.open(source) as t:
        state, tail, trace = [t.extractfile(k).read() for k in ("state", "tail", "startup")]
    data, digest = state.rsplit(b"; sha256 ", 1)
    checksum, length, journal = digest.split()
    assert sha256(data).hexdigest().encode() == checksum
    lines = trace.splitlines()
    assert lines[-1] == lines[-3] and lines[-2].startswith(b"Initialization")
    reload = int(lines[-2].split()[-2].replace(b",", b""))
    pre, extra = tail.rpartition(b"\n")[::2]
    with (run / "events.sexp").open("rb") as f:
        prefix = f.read(int(length))
        assert sha256(prefix).hexdigest().encode() == journal
        steps = prefix.count(b"\n")
        assert int(lines[-1].split()[3]) == steps
        work = secs = 0
        for row in pre.splitlines():
            other = f.readline().rstrip(b"\n")
            assert logical(row) == logical(other), row[:200]
            work += int(re.search(rb" :work (\d+)", row)[1])
            secs += float(re.search(rb" :new-time (\S+)", row)[1].replace(b"d", b"e"))
    print(run.name, steps, len(pre.splitlines()), len(extra), work, f"{secs:.3f}", reload,
          lines[-1].decode().split()[5])


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("evidence", type=Path, help="compressed evidence file")
    p.add_argument("run", type=Path)
    p.add_argument("--capture", type=Path, help="pre-resume directory")
    p.add_argument("--restart-log", type=Path, help="separate log if the new invocation did not append")
    a = p.parse_args()
    if a.capture:
        capture(a.evidence, a.capture, a.run.with_suffix(".log"), a.restart_log)
    print("run step repeated incomplete_bytes measured_cells measured_s reload_cells prior_step_s")
    verify(a.evidence, a.run)
