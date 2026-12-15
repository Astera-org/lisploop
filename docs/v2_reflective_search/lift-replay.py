"""Check the completed decisions from the first pass against the corrected logger."""
import hashlib
import sys
from pathlib import Path


def prefixes(root):
    files = sorted(f for f in root.glob("*-[01].tsv"))
    print("file\trows\tsha256_including_header")
    for path in files:
        raw = path.read_bytes()
        print(path.name, raw.count(b"\n") - 1, hashlib.sha256(raw).hexdigest(), sep="\t")


def verify(root, archive):
    rows = 0
    for line in archive.read_text().splitlines()[1:]:
        name, n, sha = line.split("\t")
        raw = b"".join((root/name).read_bytes().splitlines(True)[:int(n)+1])
        assert raw.count(b"\n") == int(n)+1 and hashlib.sha256(raw).hexdigest() == sha, name
        rows += int(n)
    print(rows, "matched prefix decisions")
    assert rows == 8814


if len(sys.argv) == 2:
    prefixes(Path(sys.argv[1]))
else:
    verify(Path(sys.argv[1]), Path(sys.argv[2]))
