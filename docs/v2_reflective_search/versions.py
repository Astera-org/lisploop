"""Restore a frozen experiment in a new directory and verify every byte.

The archive contains just Lisp and Python sources, deduplicated by
SHA-256 across experiments. Regenerate the input files separately.
Restoration never patches the current checkout or reads its kernel code.
"""
import argparse
from functools import lru_cache
from hashlib import sha256
from io import BytesIO
from pathlib import Path
from shutil import copy2
import tarfile
from tempfile import TemporaryDirectory


REPO = Path(__file__).resolve().parents[2]
VERSIONS = Path(__file__).resolve().with_name("versions")
DATA = Path("v2/gates/results/tasks/x5")
ARCHIVE = "sources.tar.xz"


def source(path, replica):
    if replica and path.is_relative_to(DATA):
        return replica / path.relative_to(DATA)
    return REPO / path


def is_code(path):
    return path.suffix in {".lisp", ".py"}


def paths(manifest):
    seen = set()
    for line in manifest.read_text().splitlines():
        expected, name = line.split("  ")
        p = Path(name)
        if (not p.name or p.is_absolute() or ".." in p.parts or p in seen or len(expected) != 64
                or not set(expected) <= set("0123456789abcdef")):
            raise ValueError(f"Invalid relative path or checksum in {manifest}")
        seen.add(p)
        yield p, expected


def validate(tree, manifest):
    files = list(paths(manifest))
    if not files:
        raise ValueError("Empty manifest")
    wrong = [p for p, expected in files
             if not (tree / p).is_file() or sha256((tree / p).read_bytes()).hexdigest() != expected]
    if wrong:
        raise ValueError(f"Missing or changed files in {tree}: {wrong}")
    print(f"Checked {tree} against SHA256SUMS {sha256(manifest.read_bytes()).hexdigest()}")


@lru_cache(maxsize=1)
def sources(archive):
    """Read bytes by digest. Archive member names are never extracted."""
    code = {}
    with tarfile.open(archive, "r|xz") as src:
        for entry in src:
            digest, _, name = entry.name.partition("/")
            if not entry.isfile() or not is_code(Path(name)) or digest in code:
                raise ValueError(f"Unexpected member {entry.name}")
            contents = src.extractfile(entry).read()
            if sha256(contents).hexdigest() != digest:
                raise ValueError(f"Changed source {entry.name}")
            code[digest] = (name, contents)
    return code


def gather(tree, code):
    for path, digest in paths(tree / "SHA256SUMS"):
        if is_code(path) and digest not in code:
            data = (tree / path).read_bytes()
            if sha256(data).hexdigest() != digest:
                raise ValueError(f"Changed source {tree / path}")
            code[digest] = (path.as_posix(), data)


def bundle(code, archive):
    # Keep versions of the same file adjacent for solid compression.
    with tarfile.open(archive, "x:xz", preset=6) as dst:
        for digest in sorted(code, key=lambda h: (code[h][0], h)):
            name, contents = code[digest]
            entry = tarfile.TarInfo(f"{digest}/{name}")
            entry.size = len(contents)
            dst.addfile(entry, BytesIO(contents))


def index(folder):
    members = [folder / ARCHIVE, *sorted(folder.glob("*/SHA256SUMS"))]
    with (folder / "SHA256SUMS").open("w") as out:
        for member in members:
            print(sha256(member.read_bytes()).hexdigest(), " " + member.relative_to(folder).as_posix(), file=out)


def save(original, version, replica=None):
    """Maintainer operation. Add a new, uniquely named source freeze."""
    if version.exists():
        raise FileExistsError(version)
    manifest = original / "SHA256SUMS"
    validate(original, manifest)
    archive = version.parent / ARCHIVE
    code = dict(sources(archive)) if archive.is_file() else {}
    gather(original, code)
    with TemporaryDirectory(dir=version.parent) as workspace:
        temp = Path(workspace)
        new = temp / version.name
        new.mkdir()
        copy2(manifest, new / "SHA256SUMS")
        bundle(code, temp / ARCHIVE)
        restore(temp / "test-restore", new, replica)
        (temp / ARCHIVE).replace(archive)
        new.rename(version)
    sources.cache_clear()
    index(version.parent)


def restore(dest, version, replica=None):
    manifest = version / "SHA256SUMS"
    files = list(paths(manifest))
    code = sources(version.parent / ARCHIVE)
    for p, digest in files:
        if is_code(p):
            if digest not in code:
                raise ValueError(f"Missing frozen source for {p}")
        elif not source(p, replica).is_file():
            raise SystemExit(f"Missing {p}. Regenerate the input files before restoring.")
    dest.mkdir(parents=True)
    for p, digest in files:
        (dest / p.parent).mkdir(parents=True, exist_ok=True)
        if is_code(p):
            (dest / p).write_bytes(code[digest][1])
        else:
            copy2(source(p, replica), dest / p)
    validate(dest, manifest)
    copy2(manifest, dest / "SHA256SUMS")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=["restore", "save", "check"])
    parser.add_argument("version")
    parser.add_argument("path", type=Path)
    parser.add_argument("--replica", type=Path, help="Independent generated X5 dataset")
    opts = parser.parse_args()
    if not opts.version.replace("-", "").isalnum():
        parser.error("Invalid experiment name")
    folder = VERSIONS / opts.version
    if opts.action == "check":
        validate(opts.path, folder / "SHA256SUMS")
    else:
        (restore if opts.action == "restore" else save)(opts.path, folder, opts.replica)
