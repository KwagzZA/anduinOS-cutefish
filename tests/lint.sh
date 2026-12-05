#!/usr/bin/env bash
# lint.sh: shellcheck on every shell script in the tree, including the ones
# the ISO installs (iso/overlay/usr/libexec). Needs Docker.
#
# Usage: tests/lint.sh

set -uo pipefail
# shellcheck source=tests/lib.sh
. "$(dirname "$0")/lib.sh"
need_docker
IMAGE="${SHELLCHECK_IMAGE:-koalaman/shellcheck:stable}"

section "shellcheck"
mapfile -t files < <(cd "$ROOT" && {
  find build.sh scripts install tests -name '*.sh' -type f
  find iso/overlay/usr/libexec -type f
} | sort)
for f in "${files[@]}"; do
  if out="$(docker run --rm -v "$ROOT:/mnt:ro" -w /mnt "$IMAGE" -x "$f" 2>&1)"; then
    ok "$f"
  else
    bad "$f"
    printf '%s\n' "$out" | sed 's/^/        /'
  fi
done
summary
