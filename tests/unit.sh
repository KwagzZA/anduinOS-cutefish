#!/usr/bin/env bash
# unit.sh: the unit tests in tests/unit/, each in a fresh Ubuntu 26.04
# container (they write to /etc and /var). Needs Docker; no image of ours.
#
# Usage: tests/unit.sh

set -uo pipefail
# shellcheck source=tests/lib.sh
. "$(dirname "$0")/lib.sh"
need_docker
IMAGE="${UNIT_IMAGE:-ubuntu:26.04}"

rc=0
for t in "$ROOT"/tests/unit/*.test.sh; do
  docker run --rm -v "$ROOT:/repo:ro" "$IMAGE" bash "/repo/tests/unit/$(basename "$t")" || rc=1
done
exit $rc
