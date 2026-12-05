#!/usr/bin/env bash
# iso-boot-test.sh: boot an ISO in QEMU (KVM, UEFI, std VGA) and screenshot it
# every INTERVAL seconds until DURATION. Run as root in a FRESH throwaway
# container of anduish/anduinos-tools with /dev/kvm:
#
#   docker run --rm --device /dev/kvm --memory 8g -v <iso>:/test.iso:ro \
#     -v <shots-dir>:/shots -v <repo>:/repo:ro \
#     anduish/anduinos-tools:<ver> bash /repo/scripts/iso-boot-test.sh
#
# Writes /shots/t-<seconds>s.png, /shots/serial.log and /shots/qemu.log.
# Exits non-zero if QEMU dies before DURATION. tests/iso.sh adds
# BOOT_ARGS="console=ttyS0 ..." so the system log reaches serial.log, and
# checks it; the screenshots are evidence for a person.

set -euo pipefail
INTERVAL="${INTERVAL:-30}"
DURATION="${DURATION:-420}"
SHOTS=/shots
export DEBIAN_FRONTEND=noninteractive

apt-get update -qq
apt-get install -y -qq --no-install-recommends qemu-system-x86 qemu-utils ovmf >/dev/null
cp /usr/share/OVMF/OVMF_VARS_4M.fd /tmp/vars.fd
qemu-img create -q -f qcow2 /tmp/disk.qcow2 25G

qemu-system-x86_64 -enable-kvm -machine q35 -cpu host -smp 4 -m 6144 \
  -drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd \
  -drive if=pflash,format=raw,file=/tmp/vars.fd \
  -drive file=/tmp/disk.qcow2,if=virtio,format=qcow2 \
  -cdrom /test.iso -boot d \
  -vga std -display none -nic user,model=virtio-net-pci \
  -serial file:"$SHOTS/serial.log" \
  -monitor unix:/tmp/mon,server,nowait >"$SHOTS/qemu.log" 2>&1 &
QEMU=$!

monitor() {
  python3 - "$1" <<'EOF'
import socket, sys, time
s = socket.socket(socket.AF_UNIX)
s.connect("/tmp/mon")
s.recv(4096)
s.sendall((sys.argv[1] + "\n").encode())
time.sleep(1.5)
s.close()
EOF
}

for _ in $(seq 1 20); do [[ -S /tmp/mon ]] && break; sleep 0.5; done

# QEMU key names for typing text.
keys_for() {
  local s="$1" c out="" i
  for ((i = 0; i < ${#s}; i++)); do
    c="${s:i:1}"
    case "$c" in
      [a-z0-9]) out+=" $c" ;;
      [A-Z]) out+=" shift-${c,,}" ;;
      ' ') out+=" spc" ;;
      .) out+=" dot" ;;
      =) out+=" equal" ;;
      -) out+=" minus" ;;
      _) out+=" shift-minus" ;;
      ,) out+=" comma" ;;
      /) out+=" slash" ;;
      :) out+=" shift-semicolon" ;;
      *) echo "BOOT_ARGS: can't type '$c'" >&2; exit 2 ;;
    esac
  done
  echo "$out"
}
# Optional: BOOT_ARGS="..." appended to the kernel command line of the boot
# menu's first entry (AnduinOS's layout: a submenu, then setparams, a blank
# line, gfxpayload, and the linux line fourth). Same as BOOT_KEYS below.
if [[ -n "${BOOT_ARGS:-}" ]]; then
  BOOT_KEYS="ret e down down down ctrl-e spc $(keys_for "$BOOT_ARGS") ctrl-x"
fi
# Optional: BOOT_KEYS="e down ... ctrl-x" (QEMU key names) typed at the boot
# menu BOOT_KEYS_AT seconds after start, e.g. to add a kernel parameter.
# Screenshots: boot-1-before.png, then boot-2-typed.png before the last key.
if [[ -n "${BOOT_KEYS:-}" ]]; then
  sleep "${BOOT_KEYS_AT:-4}"
  monitor "screendump $SHOTS/boot-1-before.png -f png"
  read -ra bk <<<"$BOOT_KEYS"
  for ((i = 0; i < ${#bk[@]}; i++)); do
    ((i == ${#bk[@]} - 1)) && monitor "screendump $SHOTS/boot-2-typed.png -f png"
    monitor "sendkey ${bk[i]}"
  done
  echo "typed ${#bk[@]} keys at the boot menu"
fi
rc=0
for ((t = INTERVAL; t <= DURATION; t += INTERVAL)); do
  sleep "$INTERVAL"
  if ! kill -0 "$QEMU" 2>/dev/null; then
    echo "QEMU exited before ${t}s (qemu.log)" >&2
    rc=1
    break
  fi
  monitor "screendump $SHOTS/t-$(printf '%03d' "$t")s.png -f png"
  echo "screenshot at ${t}s"
done
# Optional: KEYS="meta_l esc ..." (QEMU key names; a-b-c for a chord) pressed
# one at a time after DURATION, with a screenshot 3 s after each.
n=0
for key in ${KEYS:-}; do
  kill -0 "$QEMU" 2>/dev/null || break
  n=$((n + 1))
  monitor "sendkey $key"
  sleep 3
  monitor "screendump $SHOTS/key-$(printf '%02d' "$n")-$key.png -f png"
  echo "screenshot after key $key"
done
kill -0 "$QEMU" 2>/dev/null && { monitor quit || kill "$QEMU"; }
wait "$QEMU" 2>/dev/null || true
exit $rc
