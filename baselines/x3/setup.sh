#!/bin/sh
# Copy the trees this baseline needs into the work directory. The repository is not written to.
W="$(cd "$(dirname "$0")" && pwd)"
SRC="${REPO:-$(cd "$W/../.." && pwd)}"
X3_BASE_COMMIT="${X3_BASE_COMMIT:-65d1df2}"
AUDIT_COMMIT="${AUDIT_COMMIT:-f4339b2}"
mkdir -p "$W/kernel" "$W/logs" "$W/vr"
rm -rf "$W/kernel/v2" "$W/vr/orig" "$W/vr/run"
git -C "$SRC" archive "$X3_BASE_COMMIT" v2 | tar -x -C "$W/kernel"
mkdir -p "$W/vr/orig"
git -C "$SRC" archive "$AUDIT_COMMIT" plan_v2c_audit/verify-review \
  | tar -x --strip-components=2 -C "$W/vr/orig"
# a second, writable copy of the prototype run directory (its scripts write into logs/ beside themselves)
cp -a "$W/vr/orig" "$W/vr/run"
rm -rf "$W/vr/run/logs"
mkdir -p "$W/vr/run/logs"
( cd "$SRC" && git rev-parse HEAD && git status --short ) > "$W/logs/repo-state-before.txt" 2>&1
sbcl --version > "$W/logs/sbcl-version.txt" 2>&1
echo "copied; repo state in logs/repo-state-before.txt"
