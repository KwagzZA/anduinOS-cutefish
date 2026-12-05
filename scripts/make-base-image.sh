#!/usr/bin/env bash
# make-base-image.sh: official AnduinOS ISO -> Docker images that look like an
# installed AnduinOS system.
#
#   anduish/anduinos:<ver>        the installed system (live-only packages purged
#                                 exactly as AnduinOS's own installer does)
#   anduish/anduinos-tools:<ver>  the same + a non-root `builder` user and
#                                 packaging/inspection tools (no Cutefish build deps)
#
# Runs on the build VM as root (needs loop mount + docker). Idempotent: an image
# that already exists for the same ISO checksum is reused unless --force is given.
#
# Usage: make-base-image.sh [--force]
# Env:   WORK (default /srv/anduish-cutefish/work), ISO_VERSION (default 2.0.6)

set -euo pipefail

ISO_VERSION="${ISO_VERSION:-2.0.6}"
WORK="${WORK:-/srv/anduish-cutefish/work}"
ISO_NAME="AnduinOS-${ISO_VERSION}-amd64.iso"
BASE_URL="https://cf.anduinos.com"
TAG="${ISO_VERSION}"
IMG_RAW="anduish/anduinos-raw:${TAG}"
IMG_BASE="anduish/anduinos:${TAG}"
IMG_TOOLS="anduish/anduinos-tools:${TAG}"
# Bump when the tools image recipe below changes, so existing images are rebuilt.
TOOLS_REV=2
FORCE=0
[[ "${1:-}" == "--force" ]] && FORCE=1

log() { printf '[make-base-image] %s\n' "$*" >&2; }
die() { log "ERROR: $*"; exit 1; }

[[ $EUID -eq 0 ]] || die "run as root on the build VM (loop mount + docker import)"
command -v unsquashfs >/dev/null || die "unsquashfs missing (apt install squashfs-tools)"
command -v docker >/dev/null || die "docker missing"

mkdir -p "$WORK"
cd "$WORK"

# 1. Download and verify the ISO. The checksum is the only integrity check
#    AnduinOS publishes (no GPG signature as of 2.0.6).
curl -sSfL -o "${ISO_NAME%.iso}.sha256" "${BASE_URL}/${ISO_NAME%.iso}.sha256"
if [[ ! -f "$ISO_NAME" ]] || ! sha256sum --quiet -c "${ISO_NAME%.iso}.sha256"; then
  log "downloading $ISO_NAME"
  curl -sSfL -C - -o "$ISO_NAME" "${BASE_URL}/${ISO_NAME}"
  sha256sum --quiet -c "${ISO_NAME%.iso}.sha256" || die "ISO checksum mismatch"
fi
ISO_SHA="$(cut -d' ' -f1 "${ISO_NAME%.iso}.sha256")"
log "ISO verified: $ISO_SHA"

if [[ $FORCE -eq 0 ]] && docker image inspect "$IMG_TOOLS" >/dev/null 2>&1 \
   && [[ "$(docker image inspect -f '{{ index .Config.Labels "anduish.iso.sha256" }}' "$IMG_TOOLS")" == "$ISO_SHA" ]]    && [[ "$(docker image inspect -f '{{ index .Config.Labels "anduish.tools.rev" }}' "$IMG_TOOLS")" == "$TOOLS_REV" ]]; then
  log "images already built from this ISO; use --force to rebuild"
  exit 0
fi

# 2. Extract the root filesystem. AnduinOS 2.x uses a dracut live ISO with a
#    single LiveOS/rootfs.squashfs (no casper layers).
MNT="$(mktemp -d)"
cleanup() { mountpoint -q "$MNT" && umount "$MNT"; rmdir "$MNT"; }
trap cleanup EXIT
mount -o loop,ro "$ISO_NAME" "$MNT"
[[ -f "$MNT/LiveOS/rootfs.squashfs" ]] || die "LiveOS/rootfs.squashfs not found: ISO layout changed, check it by hand"
log "ISO: $(cat "$MNT/.disk/info")"
rm -rf rootfs
unsquashfs -q -no-progress -d rootfs "$MNT/LiveOS/rootfs.squashfs"
umount "$MNT"

# 3. Read the installer's own list of live-only packages, so this follows the
#    ISO instead of a hardcoded copy.
CLEANUP_PY="rootfs/usr/lib/anduinos-installer-beta/installer_core/live_cleanup.py"
[[ -f "$CLEANUP_PY" ]] || die "installer cleanup policy not found at $CLEANUP_PY"
mapfile -t LIVE_ONLY < <(python3 -I - "$CLEANUP_PY" <<'PY'
import ast, sys
tree = ast.parse(open(sys.argv[1], encoding="utf-8").read())
want = {"LIVE_ONLY_PACKAGES", "VMWARE_GUEST_PACKAGES"}
found = set()
for node in tree.body:
    if isinstance(node, ast.Assign) and len(node.targets) == 1 \
            and getattr(node.targets[0], "id", None) in want:
        found.add(node.targets[0].id)
        for elt in node.value.elts:
            print(elt.value)
missing = want - found
if missing:
    sys.exit(f"missing in installer policy: {sorted(missing)}")
PY
)
[[ ${#LIVE_ONLY[@]} -gt 0 ]] || die "empty live-only package list"
log "live-only packages to purge: ${LIVE_ONLY[*]}"

# 4. Import, then purge live-only packages the same way the installer does
#    (keep openssh-server, which the installer marks as retained).
log "importing $IMG_RAW"
tar -C rootfs -c . | docker import \
  --change 'ENV DEBIAN_FRONTEND=noninteractive' \
  --change 'CMD ["/bin/bash"]' - "$IMG_RAW" >/dev/null

docker rm -f anduish-base-prep >/dev/null 2>&1 || true
docker run --name anduish-base-prep "$IMG_RAW" bash -euo pipefail -c "
  printf '#!/bin/sh\nexit 101\n' > /usr/sbin/policy-rc.d; chmod +x /usr/sbin/policy-rc.d
  installed=()
  for p in ${LIVE_ONLY[*]}; do
    dpkg-query -W -f='\${Status}' \"\$p\" 2>/dev/null | grep -q 'install ok installed' && installed+=(\"\$p\")
  done
  if dpkg-query -W openssh-server >/dev/null 2>&1; then apt-mark manual openssh-server >/dev/null; fi
  apt-get purge -y \"\${installed[@]}\"
  apt-get autoremove -y --purge
  apt-get clean
  rm -rf /var/lib/apt/lists/*
  rm -f /usr/sbin/policy-rc.d
"
docker commit \
  --change "LABEL anduish.iso=${ISO_NAME} anduish.iso.sha256=${ISO_SHA}" \
  anduish-base-prep "$IMG_BASE" >/dev/null
docker rm anduish-base-prep >/dev/null
docker image rm "$IMG_RAW" >/dev/null
log "built $IMG_BASE"

# 5. Tools image: non-root builder user + packaging tools. Cutefish build deps
#    are added by build.sh, not here.
docker build -q -t "$IMG_TOOLS" \
  --label "anduish.iso=${ISO_NAME}" --label "anduish.iso.sha256=${ISO_SHA}"   --label "anduish.tools.rev=${TOOLS_REV}" - <<EOF >/dev/null
FROM ${IMG_BASE}
RUN printf '#!/bin/sh\nexit 101\n' > /usr/sbin/policy-rc.d && chmod +x /usr/sbin/policy-rc.d \\
 && apt-get update \\
 && apt-get install -y --no-install-recommends sudo fakeroot build-essential devscripts \\
      debhelper dh-cmake equivs lintian apt-file reprepro gnupg minisign shellcheck \\
      git ca-certificates curl \\
 && apt-file update \\
 && useradd -m -s /bin/bash builder \\
 && echo 'builder ALL=(root) NOPASSWD: /usr/bin/apt-get, /usr/bin/apt, /usr/bin/dpkg, /usr/bin/mk-build-deps, /usr/bin/true' > /etc/sudoers.d/builder \\
 && chmod 0440 /etc/sudoers.d/builder
EOF
log "built $IMG_TOOLS"

# 6. Record facts for BUILD_LOG.md.
{
  echo "iso=${ISO_NAME}"
  echo "iso_sha256=${ISO_SHA}"
  echo "base_image_id=$(docker image inspect -f '{{.Id}}' "$IMG_BASE")"
  echo "tools_image_id=$(docker image inspect -f '{{.Id}}' "$IMG_TOOLS")"
  echo "purged=${LIVE_ONLY[*]}"
  echo "--- /etc/os-release"
  docker run --rm "$IMG_BASE" cat /etc/os-release
} > base-image.info
rm -rf rootfs
log "done; details in $WORK/base-image.info"
