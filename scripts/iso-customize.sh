#!/usr/bin/env bash
# iso-customize.sh: install the Cutefish packages into an unpacked AnduinOS
# live root filesystem and make Cutefish the default session. Run as root in a
# privileged throwaway container (privileged only for the chroot's mounts):
#
#   docker run --rm --privileged -v <rootfs>:/rootfs -v <debs>:/debs:ro \
#     -v <repo>:/repo:ro -v <report>:/report \
#     anduish/anduinos-tools:<ver> bash /repo/scripts/iso-customize.sh
#
# Rules: removes nothing (stops if apt would), never changes the kernel or
# dracut (the ISO's own vmlinuz/initrd must keep matching the modules in the
# image), and leaves APT's lists and cache as empty as AnduinOS ships them.
# Writes /report/filesystem.manifest and /report/install*.txt.

# shellcheck disable=SC2016  # dpkg-query's ${...} format strings are literal
set -euo pipefail

R=/rootfs
REPORT=/report
SESSION=cutefish-wayland.desktop
mkdir -p "$REPORT"
die() { echo "iso-customize: $*" >&2; exit 1; }

[[ -x $R/usr/bin/apt-get && -f $R/etc/os-release ]] || die "no root filesystem at $R"
mapfile -t DEBS < <(find /debs -maxdepth 1 -name '*.deb' ! -name '*-dev_*' -printf '%f\n' | sort)
[[ ${#DEBS[@]} -gt 0 ]] || die "no packages in /debs"

mounts=()
held=()
cleanup() {
  local i
  rm -f "$R/usr/sbin/policy-rc.d"
  for ((i = ${#mounts[@]} - 1; i >= 0; i--)); do umount -l "${mounts[i]}" 2>/dev/null || true; done
  rmdir "$R/tmp/anduish-debs" 2>/dev/null || true
}
trap cleanup EXIT
mnt() { mount "$@"; mounts+=("${!#}"); }

mnt -t proc proc "$R/proc"
mnt -t sysfs sys "$R/sys"
mnt --bind /dev "$R/dev"
mnt --bind /dev/pts "$R/dev/pts"
mnt -t tmpfs tmpfs "$R/run"
mkdir -p "$R/tmp/anduish-debs"
mnt --bind -o ro /debs "$R/tmp/anduish-debs"

# DNS: /etc/resolv.conf points into /run (systemd-resolved), which is a fresh
# tmpfs here, so nothing under /etc changes.
target="$(readlink "$R/etc/resolv.conf" || true)"
[[ $target == */run/systemd/resolve/* ]] || die "unexpected /etc/resolv.conf: ${target:-not a link}"
mkdir -p "$R/run/systemd/resolve"
cp /etc/resolv.conf "$R/run/systemd/resolve/$(basename "$target")"

printf '#!/bin/sh\nexit 101\n' >"$R/usr/sbin/policy-rc.d"
chmod 755 "$R/usr/sbin/policy-rc.d"

in_root() {
  chroot "$R" /usr/bin/env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin HOME=/root LANG=C.UTF-8 \
    DEBIAN_FRONTEND=noninteractive "$@"
}

# Hold the kernel and the initrd tools for the install, then restore holds.
mapfile -t already < <(in_root apt-mark showhold)
mapfile -t kernel < <(in_root dpkg-query -W -f='${db:Status-Abbrev} ${Package}\n' 'linux-*' 'dracut*' 2>/dev/null \
  | awk '$1 == "ii" { print $2 }')
for p in "${kernel[@]}"; do
  [[ " ${already[*]} " == *" $p "* ]] || held+=("$p")
done
[[ ${#held[@]} -eq 0 ]] || in_root apt-mark hold "${held[@]}" >/dev/null

PATHS=()
for d in "${DEBS[@]}"; do PATHS+=("/tmp/anduish-debs/$d"); done

in_root apt-get update -qq
in_root apt-get install -s "${PATHS[@]}" >"$REPORT/install-sim.txt" 2>&1 || die "install does not resolve (install-sim.txt)"
if grep -E '^Remv' "$REPORT/install-sim.txt"; then die "install would remove the packages above"; fi
if grep -E '^Inst (linux-|dracut)' "$REPORT/install-sim.txt"; then die "install would change the kernel or dracut"; fi
in_root apt-get install -y "${PATHS[@]}" >"$REPORT/install.txt" 2>&1 || die "install failed (install.txt)"
in_root apt-get check >/dev/null || die "broken packages after install"
[[ -z "$(in_root dpkg --audit)" ]] || die "half-configured packages after install"

[[ ${#held[@]} -eq 0 ]] || in_root apt-mark unhold "${held[@]}" >/dev/null
in_root apt-get clean
find "$R/var/lib/apt/lists" -mindepth 1 -maxdepth 1 ! -name lock ! -name partial -exec rm -rf {} +

# Our own files: iso/overlay/ in the repo, copied as they are (scripts under
# usr/libexec 755, everything else 644, all owned by root). What each does:
#   anduish-default-session   Cutefish for login users with no saved session
#                             (GDM 49 has no default-session setting).
#   anduish-dm-autologin      copies the automatic login AnduinOS writes for
#                             GDM (live session; installer option) to cutefish-dm.
#   cutefish-dm.service.d     orders cutefish-dm after both, by name.
#   autostart                 opens the installer in the Cutefish live session
#                             (AnduinOS's own entry is OnlyShowIn=GNOME).
#   tmpfiles.d                restores the /Applications ACL squashfs drops.
#   skel compositor.conf      Windows key opens the app list for new accounts.
[[ -f $R/usr/share/wayland-sessions/$SESSION ]] || die "$SESSION missing after install"
[[ -x $R/usr/bin/cutefish-dm ]] || die "cutefish-dm missing after install"
OVERLAY=/repo/iso/overlay
[[ -d $OVERLAY ]] || die "no $OVERLAY"
while IFS= read -r -d '' f; do
  rel="${f#"$OVERLAY"/}"
  mode=644
  [[ $rel == usr/libexec/* ]] && mode=755
  install -D -o root -g root -m "$mode" "$f" "$R/$rel"
done < <(find "$OVERLAY" -type f -print0)

for unit in anduish-default-session.service anduish-dm-autologin.service; do
  in_root systemctl enable "$unit" >/dev/null 2>&1
  [[ -L $R/etc/systemd/system/graphical.target.wants/$unit ]] || die "could not enable $unit"
done

# Cutefish's login screen (cutefish-dm) instead of GDM. It lists every
# session, GNOME included. GDM stays installed; switching back is
# `systemctl enable --force gdm3.service`.
in_root systemctl enable --force cutefish-dm.service >/dev/null 2>&1
echo /usr/bin/cutefish-dm >"$R/etc/X11/default-display-manager"
[[ "$(readlink "$R/etc/systemd/system/display-manager.service")" == *cutefish-dm.service ]] \
  || die "could not make cutefish-dm the display manager"

in_root dpkg-query -W -f='${Package} ${Version}\n' >"$REPORT/filesystem.manifest"
echo "iso-customize: installed ${#DEBS[@]} packages; default session $SESSION; login screen cutefish-dm"
