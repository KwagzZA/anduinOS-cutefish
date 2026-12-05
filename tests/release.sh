#!/usr/bin/env bash
# release.sh: test the download AnduinOS users get. scripts/make-release.sh
# packs the build (signed with a throwaway key), then, in a fresh AnduinOS
# container, install.sh must refuse a damaged or re-signed copy, install as an
# administrator would (sudo) without removing anything, set up the Windows key
# for every account but the ones that chose otherwise, and uninstall.sh must
# take it all away again. Details: tests/release/in-container.sh.
#
# Usage: tests/release.sh <dir-with-debs>
# Needs: Docker, the anduish/anduinos-tools image, network access (apt).
#        About 10 minutes, 4 GB memory.

set -uo pipefail
# shellcheck source=tests/lib.sh
. "$(dirname "$0")/lib.sh"
DEBS="$(cd "${1:?usage: tests/release.sh <dir-with-debs>}" && pwd)"
need_docker
IMG="$(tools_image)" || exit 2
OUT="$(results_dir release)"

docker run --rm --name "anduish-test-release-$$" --memory 4g --user root \
  -v "$DEBS:/builds/$(basename "$DEBS"):ro" -e "BUILD=/builds/$(basename "$DEBS")" -v "$OUT:/out" -v "$ROOT:/repo:ro" \
  "$IMG" bash /repo/tests/release/in-container.sh 2>&1 | tee "$OUT/run.log"
rc=${PIPESTATUS[0]}
echo "  evidence: $OUT"
exit "$rc"
