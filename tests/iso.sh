#!/usr/bin/env bash
# iso.sh: boot an anduish ISO in QEMU (KVM, UEFI) twice and check the system
# log, which the boot sends to the virtual serial port:
#
#   1. live: as a user would. The media check passes, our boot services run,
#      Cutefish's login screen (cutefish-dm) logs the live user in to
#      Cutefish, nothing crashes, and no systemd unit fails that doesn't also
#      fail on the stock AnduinOS ISO (tests/iso/known-failures.txt). Then the
#      Windows key is pressed: the screen must change (the app list opens).
#   2. login screen: the same with automatic login masked, so cutefish-dm
#      must show its login screen and log nobody in.
#
# scripts/iso-boot-test.sh runs QEMU; it types the extra kernel arguments at
# the boot menu, so the ISO's own boot loader and menu are what's tested.
# Screenshots are kept as evidence.
#
# Usage: tests/iso.sh <anduish.iso> [<stock-anduinos.iso>]
#   With a stock AnduinOS ISO as well, it is booted the same way first and its
#   failed units are printed, to refresh known-failures.txt.
# Needs: Docker, /dev/kvm, the anduish/anduinos-tools image, network access
#        (apt, for QEMU). About 10 minutes, 8 GB memory.

set -uo pipefail
# shellcheck source=tests/lib.sh
. "$(dirname "$0")/lib.sh"
ISO="$(realpath "${1:?usage: tests/iso.sh <anduish.iso> [<stock.iso>]}")"
STOCK="${2:+$(realpath "$2")}"
LOGARGS="console=tty0 console=ttyS0,115200 systemd.journald.forward_to_console=1"
KNOWN="$ROOT/tests/iso/known-failures.txt"

section "iso ($(basename "$ISO"))"
if [[ ! -e /dev/kvm ]]; then
  skip "no /dev/kvm on this machine"
  summary
  exit
fi
need_docker
IMG="$(tools_image)" || exit 2
OUT="$(results_dir iso)"

# boot <name> <iso> <extra docker args...>: one QEMU run into $OUT/<name>/.
boot() {
  local name="$1" iso="$2"
  shift 2
  mkdir -p "$OUT/$name"
  docker run --rm --name "anduish-test-iso-$name-$$" --device /dev/kvm --memory 8g \
    "$@" -v "$iso:/test.iso:ro" -v "$OUT/$name:/shots" -v "$ROOT:/repo:ro" \
    "$IMG" bash /repo/scripts/iso-boot-test.sh >"$OUT/$name/run.log" 2>&1
}
# The serial log without colour codes.
log() { sed 's/\x1b\[[0-9;:]*m//g' "$OUT/$1/serial.log" 2>/dev/null; }
has() { grep -aqE "$2" < <(log "$1"); }
failed_units() {
  log "$1" | grep -aoE 'systemd\[1\]: [^ ]+: (Failed with result|Job [^ ]+ failed with result)' \
    | awk '{ sub(/:$/, "", $2); print $2 }' | sort -u
}
new_failures() { comm -23 <(failed_units "$1") <(grep -v '^#' "$KNOWN" | sort -u); }
# Crash reports only (systemd-coredump's own startup lines don't count).
crashes() {
  log "$1" | grep -aE 'systemd-coredump\[[0-9]+\]: Process [0-9]+ .* dumped core|segfault at|traps: .* general protection' || true
}

if [[ -n $STOCK ]]; then
  boot stock "$STOCK" -e DURATION=210 -e "BOOT_ARGS=$LOGARGS"
  echo "  units that fail on the stock ISO (for $KNOWN):"
  failed_units stock | sed 's/^/        /'
fi

# 1. live session
boot live "$ISO" -e DURATION=210 -e "BOOT_ARGS=$LOGARGS" -e "KEYS=meta_l esc"
check "QEMU ran the whole time" grep -q 'screenshot after key esc' "$OUT/live/run.log"
check "installation media check passed" has live 'ANDUINOS_MEDIA_RESULT=passed'
check "anduish-default-session.service finished" has live 'Finished anduish-default-session\.service'
check "anduish-dm-autologin.service finished" has live 'Finished anduish-dm-autologin\.service'
check "cutefish-dm is the display manager" has live 'Started cutefish-dm\.service'
check "the live user was logged in by cutefish-dm" has live 'pam_unix\(cutefish-dm:session\): session opened for user live\('
check "the session is Cutefish" has live "XDG_CURRENT_DESKTOP='Cutefish'"
check "the Cutefish compositor started" has live 'cutefish-compositor started'
c="$(crashes live)"
check "nothing crashed${c:+: $c}" test -z "$c"
n="$(new_failures live | tr '\n' ' ')"
check "no systemd unit failed that doesn't fail on stock AnduinOS${n:+ (new: $n)}" test -z "$n"
differs() { [[ -s $1 && -s $2 ]] && ! cmp -s "$1" "$2"; }
last="$(find "$OUT/live" -name 't-*.png' | sort | tail -1)"
check "the Windows key changed the screen (app list; see key-01-meta_l.png)" \
  differs "$last" "$OUT/live/key-01-meta_l.png"

# 2. login screen
boot login "$ISO" -e DURATION=150 -e "BOOT_ARGS=$LOGARGS systemd.mask=anduish-dm-autologin"
check "cutefish-dm started" has login 'Started cutefish-dm\.service'
check "its login screen came up" has login 'session opened for user cutefish-greeter'
nobody_in() { ! has login 'pam_unix\(cutefish-dm:session\): session opened'; }
check "nobody was logged in automatically" nobody_in
c="$(crashes login)"
check "nothing crashed${c:+: $c}" test -z "$c"

echo "  evidence: $OUT"
summary
