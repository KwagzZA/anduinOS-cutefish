#!/usr/bin/env bash
# make-iso.sh: remaster the official AnduinOS ISO with the Cutefish packages of
# one build, Cutefish as the default session. Run as root on the build machine,
# from the repo checkout:
#
#   ./scripts/make-iso.sh <build-id>       e.g. 20261204200056
#
# Keeps AnduinOS's kernel, initrd, boot loader, installer and volume label as
# shipped; replaces the root filesystem image and the files that describe it
# (filesystem.manifest, filesystem.size, md5sum.txt, .disk/info), then embeds
# a fresh ISO checksum. Output: $WORK/out/iso/anduish-<ver>-cutefish-<id>-amd64.iso
# and its .sha256.

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="${WORK:-/srv/anduish-cutefish}"
ID="${1:?usage: make-iso.sh <build-id>}"
[[ $ID =~ ^[0-9]{14}$ ]] || { echo "build id looks wrong: $ID" >&2; exit 1; }
[[ $EUID -eq 0 ]] || { echo "run as root (loop mounts, chroot)" >&2; exit 1; }

ISO_VERSION="$(tr -d '\r' <"$HERE/sources.lock" | awk '$1 == "anduinos-iso" { sub(/.*AnduinOS-/, "", $3); sub(/-amd64.iso/, "", $3); print $3 }')"
[[ -n $ISO_VERSION ]] || { echo "anduinos-iso missing from sources.lock" >&2; exit 1; }
IMG="anduish/anduinos-tools:$ISO_VERSION"
ISO="$WORK/work/AnduinOS-$ISO_VERSION-amd64.iso"
DEBS="$WORK/out/$ID"
D="$WORK/iso/$ID"
OUT="$WORK/out/iso"
NAME="anduish-$ISO_VERSION-cutefish-$ID-amd64.iso"

echo "== verify inputs"
(cd "$WORK/work" && sha256sum -c "AnduinOS-$ISO_VERSION-amd64.sha256")
(cd "$DEBS" && sha256sum -c --quiet SHA256SUMS)

rm -rf "$D"
mkdir -p "$D/report" "$D/tree/LiveOS" "$D/tree/.disk" "$OUT"
MNT="$(mktemp -d)"
cleanup() { umount "$MNT" 2>/dev/null || true; rmdir "$MNT" 2>/dev/null || true; }
trap cleanup EXIT
mount -o loop,ro "$ISO" "$MNT"

echo "== unpack the root filesystem"
unsquashfs -q -n -d "$D/rootfs" "$MNT/LiveOS/rootfs.squashfs" >/dev/null

echo "== install Cutefish into it"
docker run --rm --privileged --name anduish-iso-customize \
  -v "$D/rootfs:/rootfs" -v "$DEBS:/debs:ro" -v "$HERE:/repo:ro" -v "$D/report:/report" \
  "$IMG" bash /repo/scripts/iso-customize.sh

echo "== repack (zstd-19, 1 MiB blocks, as AnduinOS ships it)"
mksquashfs "$D/rootfs" "$D/tree/LiveOS/rootfs.squashfs" -noappend -quiet \
  -comp zstd -Xcompression-level 19 -b 1M -no-duplicates -xattrs -processors 12
cp "$D/report/filesystem.manifest" "$D/tree/LiveOS/filesystem.manifest"
du -sx --block-size=1 "$D/rootfs" | cut -f1 >"$D/tree/LiveOS/filesystem.size"
printf 'AnduinOS %s resolute + Cutefish (anduish remaster %s) amd64\n' "$ISO_VERSION" "$ID" >"$D/tree/.disk/info"

# md5sum.txt: AnduinOS's list, with new sums for the files replaced here.
changed=(LiveOS/rootfs.squashfs LiveOS/filesystem.manifest LiveOS/filesystem.size .disk/info)
cp "$MNT/md5sum.txt" "$D/tree/md5sum.txt"
for rel in "${changed[@]}"; do
  grep -q "  ./$rel\$" "$D/tree/md5sum.txt" || { echo "$rel not in md5sum.txt" >&2; exit 1; }
  sum="$(md5sum "$D/tree/$rel" | cut -d' ' -f1)"
  sed -i "s#^[0-9a-f]\{32\}  ./${rel//./\\.}\$#$sum  ./$rel#" "$D/tree/md5sum.txt"
done
(cd "$D/tree" && for rel in "${changed[@]}"; do grep "  ./$rel\$" md5sum.txt; done | md5sum -c --quiet)

echo "== write the ISO (boot records replayed from the original)"
rm -f "$OUT/$NAME" "$OUT/$NAME.sha256"
maps=()
for rel in "${changed[@]}" md5sum.txt; do maps+=(-map "/tree/$rel" "/$rel"); done
docker run --rm --name anduish-iso-write -v "$ISO:/in.iso:ro" -v "$D/tree:/tree:ro" -v "$OUT:/out" -v "$D/report:/report" "$IMG" bash -euo pipefail -c "
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -qq && apt-get install -y -qq --no-install-recommends xorriso isomd5sum >/dev/null
  xorriso -indev /in.iso -outdev /out/$NAME -boot_image any replay ${maps[*]} -commit >/report/xorriso.log 2>&1 \
    || { tail -20 /report/xorriso.log; exit 1; }
  implantisomd5 --force /out/$NAME >/dev/null
  checkisomd5 /out/$NAME | tail -1
  chown $(stat -c %u:%g "$OUT") /out/$NAME
"
(cd "$OUT" && sha256sum "$NAME" >"$NAME.sha256")

echo "== done"
ls -l "$OUT/$NAME"
cat "$OUT/$NAME.sha256"
rm -rf "$D/rootfs"
