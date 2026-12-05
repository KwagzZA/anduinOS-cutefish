#!/usr/bin/env bash
# build-in-container.sh: runs as `builder` inside anduish/anduinos-tools.
# Checks out exactly what sources.lock pins, applies patches/<repo>/*.patch,
# fetches Skia/PDFium/Zig with upstream's own verified scripts, then builds
# every package with upstream's packaging (debian/build.sh).
#
# Mounts: /repo (this project, read-only), /build (work dir, writable).
# Env:    JOBS (parallel jobs), REVISION (Debian revision, e.g. 0anduin1),
#         WITH_COMPUTER_USE (1 to also build cutefish-computer-use).

set -euo pipefail

JOBS="${JOBS:-8}"
REVISION="${REVISION:-0anduin1}"
WITH_COMPUTER_USE="${WITH_COMPUTER_USE:-0}"
LOCK=/repo/sources.lock
SRC=/build/src

log() { printf '\n[build %(%H:%M:%S)T] %s\n' -1 "$*"; }

[[ "$(id -un)" == builder ]] || { echo "must run as builder, not $(id -un)" >&2; exit 1; }

# Projects we build, in upstream's terms. Not built: cutefish-dm (GDM stays),
# cutefish-plymouth-theme (AnduinOS keeps its boot splash), cutefish-installer,
# cutefish-webkit (nothing we ship needs it), cutefish-computer-use (opt-in).
# cutefish-dm is built but not in the meta-package: it replaces GDM only when
# someone switches to it (install/use-cutefish-login.sh).
# Listed in the dependency order upstream's build.sh computes, so KEEP_GOING
# can build them one at a time.
PROJECTS=(cutefish-toolkit cutefish-framework qt-plugins icons wallpapers
  cutefish-core cutefish-compositor cutefish-dm filemanager cutefish-ghostty-vt terminal
  xdg-desktop-portal-cutefish settings system-monitor disk-utility clock
  text-editor video-player calendar calculator preview cutefish-desktop)
if [[ "$WITH_COMPUTER_USE" == 1 ]]; then
  PROJECTS+=(cutefish-computer-use)
fi

# 1. Fresh checkouts at the pinned commits.
log "checking out sources.lock"
rm -rf "$SRC"
mkdir -p "$SRC"
while read -r name kind url ref _; do
  [[ -z "$name" || "$name" == \#* || "$kind" != git ]] && continue
  case "$name" in skia | pdfium) continue ;; esac # fetched by upstream's scripts
  if [[ "$name" == cutefish-computer-use && "$WITH_COMPUTER_USE" != 1 ]]; then continue; fi
  git init -q "$SRC/$name"
  git -C "$SRC/$name" fetch -q --depth 1 "$url" "$ref"
  git -C "$SRC/$name" checkout -q --detach FETCH_HEAD
  [[ "$(git -C "$SRC/$name" rev-parse HEAD)" == "$ref" ]] || { echo "$name: not at $ref" >&2; exit 1; }
  echo "  $name ${ref:0:12}"
done < <(tr -d '\r' <"$LOCK")

# 2. Our patches, committed with fixed identity and dates so the resulting
#    commits (and the snapshot versions derived from them) are reproducible.
log "applying patches"
for dir in /repo/patches/*/; do
  repo="$(basename "$dir")"
  [[ -d "$SRC/$repo" ]] || { echo "patches/$repo: no such checkout" >&2; exit 1; }
  for patch in "$dir"*.patch; do
    [[ -e "$patch" ]] || continue
    git -C "$SRC/$repo" -c user.name=anduish -c user.email=anduish@localhost \
      am -q --committer-date-is-author-date "$patch" \
      || { echo "patch no longer applies: $patch" >&2; exit 1; }
    echo "  $repo: $(basename "$patch")"
  done
done

# 3. Third-party sources with upstream's own pinned, verified fetchers.
log "fetching Skia"
"$SRC/cutefish-toolkit/scripts/fetch-skia.sh"
log "fetching PDFium"
"$SRC/cutefish-framework/scripts/fetch-pdfium.sh"
log "fetching Zig (SHA-256 + minisign)"
ZIG_DIR="$("$SRC/packaging/debian/cutefish-ghostty-vt/fetch-zig.sh" /build/zig)"
export PATH="$ZIG_DIR:$PATH"
zig version

# 4. Build with upstream's packaging: dependency order, build deps installed
#    with mk-build-deps, each package installed before the ones that need it.
log "building: ${PROJECTS[*]}"
export DEB_BUILD_OPTIONS="parallel=$JOBS nocheck"
rm -rf "$SRC/packaging/out"
if [[ "${KEEP_GOING:-0}" == 1 ]]; then
  # Diagnostic mode: build each project on its own and carry on after a
  # failure, to list every problem in one run. Never used for a release.
  failed=()
  for p in "${PROJECTS[@]}"; do
    "$SRC/packaging/debian/build.sh" --install --snapshot --revision "$REVISION" "$p" \
      || { failed+=("$p"); echo "==> [$p] FAILED"; }
  done
  if [[ ${#failed[@]} -gt 0 ]]; then
    log "FAILED: ${failed[*]}"
    exit 1
  fi
else
  "$SRC/packaging/debian/build.sh" --install --snapshot --revision "$REVISION" "${PROJECTS[@]}"
fi

log "done"
ls -1 "$SRC/packaging/out/debian/"*.deb
