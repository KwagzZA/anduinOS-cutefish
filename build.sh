#!/usr/bin/env bash
# build.sh: full build from sources.lock -> .debs in $WORK/out/<build-id>/.
#
# Runs on the build machine (as root, to drive docker):
#   ./build.sh [--with-computer-use]
# The compile itself runs inside a throwaway AnduinOS container as the
# non-root `builder` user (scripts/build-in-container.sh). Works on a brand-new
# VM: the AnduinOS images are made first if missing.
#
# Env: WORK (default /srv/anduish-cutefish), JOBS (default 8; each C++ job can take several GB),
#      REVISION (Debian revision, default 0anduin1),
#      KEEP_GOING=1 (diagnostic: carry on after a failed package)

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORK="${WORK:-/srv/anduish-cutefish}"
JOBS="${JOBS:-8}"
REVISION="${REVISION:-0anduin1}"
WITH_COMPUTER_USE=0
for arg in "$@"; do
  case "$arg" in
    --with-computer-use) WITH_COMPUTER_USE=1 ;;
    *) echo "unknown option: $arg" >&2; exit 2 ;;
  esac
done

ISO_VERSION="$(tr -d '\r' <"$HERE/sources.lock" | awk '$1 == "anduinos-iso" { sub(/.*AnduinOS-/, "", $3); sub(/-amd64.iso/, "", $3); print $3 }')"
[[ -n "$ISO_VERSION" ]] || { echo "anduinos-iso missing from sources.lock" >&2; exit 1; }
IMG="anduish/anduinos-tools:${ISO_VERSION}"
BUILD_ID="$(date -u +%Y%m%d%H%M%S)"
BUILD_DIR="$WORK/build"
OUT="$WORK/out/$BUILD_ID"

[[ $EUID -eq 0 ]] || { echo "run as root on the build VM (drives docker)" >&2; exit 1; }

ISO_VERSION="$ISO_VERSION" WORK="$WORK/work" "$HERE/scripts/make-base-image.sh"

BUILDER_UID="$(docker run --rm "$IMG" id -u builder)"
mkdir -p "$BUILD_DIR" "$OUT"
chown "$BUILDER_UID" "$BUILD_DIR"

echo "[build.sh] build $BUILD_ID: image $IMG, jobs $JOBS, revision $REVISION, computer-use $WITH_COMPUTER_USE"
docker rm -f anduish-build >/dev/null 2>&1 || true
docker run --rm --name anduish-build \
  --memory 20g \
  -v "$HERE:/repo:ro" -v "$BUILD_DIR:/build" \
  -e JOBS="$JOBS" -e REVISION="$REVISION" -e WITH_COMPUTER_USE="$WITH_COMPUTER_USE" \
  -e KEEP_GOING="${KEEP_GOING:-0}" \
  --user builder "$IMG" bash /repo/scripts/build-in-container.sh

# Keep the binary packages (not -dbgsym, not the throwaway build-deps packages)
# and the build records next to them.
shopt -s nullglob
for f in "$BUILD_DIR/src/packaging/out/debian/"*.deb; do
  case "$(basename "$f")" in
    *-build-deps_* | *-dbgsym_*) ;;
    *) cp -a "$f" "$OUT/" ;;
  esac
done
cp -a "$BUILD_DIR/src/packaging/out/debian/"*.buildinfo "$OUT/" 2>/dev/null || true
cp -a "$HERE/sources.lock" "$OUT/sources.lock"
(cd "$OUT" && sha256sum ./*.deb >SHA256SUMS)
echo "[build.sh] $(find "$OUT" -name '*.deb' | wc -l) packages in $OUT"
