#!/usr/bin/env bash
# packages.sh: install-safety checks for a set of built .deb files, in a fresh
# container of the AnduinOS tools image (scripts/check-debs.sh does the work).
#
# Hard checks: lintian errors, file collisions with any AnduinOS/Ubuntu
# package, install removing or replacing anything, missing libraries, GNOME's
# defaults (terminal, session manager, display manager) changing, the
# Cutefish/Reef APT source or the excluded packages appearing, and files left
# behind or packages lost after a purge.
#
# Usage: tests/packages.sh <dir-with-debs>
# Needs: Docker, the anduish/anduinos-tools image (scripts/make-base-image.sh),
#        network access (apt). About 5 minutes, 4 GB memory.

set -uo pipefail
# shellcheck source=tests/lib.sh
. "$(dirname "$0")/lib.sh"
DEBS="$(cd "${1:?usage: tests/packages.sh <dir-with-debs>}" && pwd)"
need_docker
IMG="$(tools_image)" || exit 2
OUT="$(results_dir packages)"

section "packages ($DEBS)"
if docker run --rm --name "anduish-test-packages-$$" --memory 4g --user root \
  -v "$DEBS:/debs:ro" -v "$OUT:/report" -v "$ROOT:/repo:ro" \
  "$IMG" bash /repo/scripts/check-debs.sh >"$OUT/run.log" 2>&1; then
  ok "all hard checks passed ($OUT/checks.md)"
else
  bad "package checks ($OUT/checks.md)"
fi
grep -E '^- (❌|✅)' "$OUT/checks.md" 2>/dev/null | sed 's/^/        /'
summary
