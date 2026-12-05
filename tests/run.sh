#!/usr/bin/env bash
# run.sh: run the anduish tests. Lint and unit tests always run; the package
# release and GUI tests need built packages, the ISO test an ISO.
#
# Usage: tests/run.sh [--debs <dir>] [--iso <file>] [--stock-iso <file>]
#
#   --debs DIR        packages to test (a build's out/<build-id>/)
#   --iso FILE        an anduish ISO to boot-test (needs /dev/kvm)
#   --stock-iso FILE  the official AnduinOS ISO, booted first for comparison
#
# Env: GUI_DRM_DEVICE  free DRM device for the GUI test (skipped if unset)
#      RESULTS         where evidence goes (default tests/results/<time>/)
#
# Exit status: 0 if every test that ran passed. See tests/README.md.

set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
DEBS="" ISO="" STOCK=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --debs) DEBS="$2"; shift 2 ;;
    --iso) ISO="$2"; shift 2 ;;
    --stock-iso) STOCK="$2"; shift 2 ;;
    -h | --help) sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "unknown argument: $1 (see --help)" >&2; exit 2 ;;
  esac
done
RESULTS="${RESULTS:-$(cd "$HERE/.." && pwd)/tests/results/$(date +%Y%m%d-%H%M%S)}"
export RESULTS

failed=()
step() {
  local name="$1"
  shift
  "$@" || failed+=("$name")
}
step lint "$HERE/lint.sh"
step unit "$HERE/unit.sh"
if [[ -n $DEBS ]]; then
  step packages "$HERE/packages.sh" "$DEBS"
  step release "$HERE/release.sh" "$DEBS"
  step gui "$HERE/gui.sh" "$DEBS"
else
  printf '\n== packages, release, gui\n  SKIP  no --debs given\n'
fi
if [[ -n $ISO ]]; then
  step iso "$HERE/iso.sh" "$ISO" ${STOCK:+"$STOCK"}
else
  printf '\n== iso\n  SKIP  no --iso given\n'
fi

echo
echo "Evidence: $RESULTS"
if [[ ${#failed[@]} -eq 0 ]]; then
  echo "ALL TESTS THAT RAN PASSED"
else
  echo "FAILED: ${failed[*]}"
  exit 1
fi
