# shellcheck shell=bash
# Shared helpers for the tests/*.sh entry points (sourced, not run).

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T_PASS=0
T_FAIL=0
T_SKIP=0

ok() { printf '  PASS  %s\n' "$*"; T_PASS=$((T_PASS + 1)); }
bad() { printf '  FAIL  %s\n' "$*"; T_FAIL=$((T_FAIL + 1)); }
skip() { printf '  SKIP  %s\n' "$*"; T_SKIP=$((T_SKIP + 1)); }
section() { printf '\n== %s\n' "$*"; }

# check <description> <command...>: PASS if the command succeeds.
check() {
  local what="$1"
  shift
  if "$@"; then ok "$what"; else bad "$what"; fi
}

summary() {
  printf '\n%d passed, %d failed, %d skipped\n' "$T_PASS" "$T_FAIL" "$T_SKIP"
  [[ $T_FAIL -eq 0 ]]
}

need_docker() {
  command -v docker >/dev/null 2>&1 || { echo "docker is required" >&2; exit 2; }
  docker info >/dev/null 2>&1 || { echo "docker is installed but not usable by this user" >&2; exit 2; }
}

# The AnduinOS release this tree targets (sources.lock's anduinos-iso line).
anduinos_version() {
  tr -d '\r' <"$ROOT/sources.lock" \
    | awk '$1 == "anduinos-iso" { sub(/.*AnduinOS-/, "", $3); sub(/-amd64\.iso/, "", $3); print $3 }'
}

# The image scripts/make-base-image.sh builds from the official ISO: an
# installed AnduinOS system plus packaging and inspection tools.
tools_image() {
  local img
  img="anduish/anduinos-tools:$(anduinos_version)"
  docker image inspect "$img" >/dev/null 2>&1 \
    || { echo "missing image $img: build it with scripts/make-base-image.sh" >&2; exit 2; }
  echo "$img"
}

# Where a run's evidence goes: tests/results/<time>/ unless RESULTS is set.
results_dir() {
  local d="${RESULTS:-$ROOT/tests/results/$(date +%Y%m%d-%H%M%S)}/$1"
  mkdir -p "$d"
  (cd "$d" && pwd)
}
