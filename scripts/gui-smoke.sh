#!/usr/bin/env bash
# gui-smoke.sh: graphical smoke test on a VM's virtual display. Run as root
# inside a FRESH throwaway container of anduish/anduinos-tools, given the VM's
# DRM device (a VM's bochs-drm, or vkms; nothing else may be using it):
#
#   docker run --rm --device /dev/dri/card0 -v <out-dir>:/debs:ro \
#     -v <shots-dir>:/shots -v <repo>:/repo:ro \
#     anduish/anduinos-tools:<ver> bash /repo/scripts/gui-smoke.sh
#
# Installs the packages, then as an ordinary user starts the Cutefish
# compositor and shell on the DRM device (seatd for the seat, Mesa llvmpipe for
# rendering), opens every Cutefish app in turn, takes a screenshot of each with
# Cutefish's own cutefish-screenshot, and checks that nothing crashed.
# (--no-drm is no use here: in that mode the compositor registers neither the
# shell's D-Bus services nor any screen capture.) Writes /shots/*.png,
# per-app logs and /shots/summary.md. Exits non-zero if the compositor dies or
# an app exits within its first seconds, or a screenshot fails.
#
# Not covered (needs real hardware): a real GPU, input devices, Wi-Fi,
# Bluetooth, sound, brightness, suspend, and the full cutefish-session startup
# under GDM.

set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
SHOTS=/shots
mkdir -p "$SHOTS"

printf '#!/bin/sh\nexit 101\n' >/usr/sbin/policy-rc.d
chmod +x /usr/sbin/policy-rc.d
# Containers only: these AnduinOS updates run grub-probe, which needs a real
# boot disk, so they can't install here. A real computer updates them normally.
apt-mark hold anduinos-boot-tools anduinos-btrfs-snapshots-manager >/dev/null 2>&1 || true
apt-get update -qq
apt-get dist-upgrade -y -qq >/dev/null
mapfile -t DEBS < <(find /debs -maxdepth 1 -name '*.deb' ! -name '*-dev_*' | sort)
apt-get install -y -qq "${DEBS[@]}" >"$SHOTS/install.log" 2>&1

useradd -m -s /bin/bash kid

# The seat: seatd, not bound to a VT (a container has none).
apt-get install -y -qq --no-install-recommends seatd >>"$SHOTS/install.log" 2>&1
SEATD_VTBOUND=0 seatd -g kid >"$SHOTS/seatd.log" 2>&1 &
SEATD=$!
sleep 1
KID_UID="$(id -u kid)"
RUNDIR="/run/user/$KID_UID"
mkdir -p "$RUNDIR"
chown kid:kid "$RUNDIR" "$SHOTS"
chmod 700 "$RUNDIR"

cat >/tmp/session.sh <<'EOS'
#!/usr/bin/env bash
# Runs as `kid` inside dbus-run-session.
set -uo pipefail
SHOTS=/shots
export XDG_CURRENT_DESKTOP=Cutefish XDG_SESSION_DESKTOP=Cutefish XDG_SESSION_TYPE=wayland
export LIBSEAT_BACKEND=seatd
SUMMARY="$SHOTS/summary.md"
echo "# Graphical smoke test ($(date -u +%F\ %TZ))" >"$SUMMARY"
echo >>"$SUMMARY"
fail=0

cutefish-compositor --drm-device /dev/dri/card0 --socket cutefish-0 --no-xwayland \
  >"$SHOTS/compositor.log" 2>&1 &
COMP=$!
for _ in $(seq 1 60); do
  [[ -S "$XDG_RUNTIME_DIR/cutefish-0" ]] && break
  sleep 0.5
done
if [[ ! -S "$XDG_RUNTIME_DIR/cutefish-0" ]] || ! kill -0 "$COMP" 2>/dev/null; then
  echo "- ❌ compositor did not start (compositor.log)" >>"$SUMMARY"
  exit 1
fi
export WAYLAND_DISPLAY=cutefish-0
sleep 8 # let the shell (dock, menu bar, wallpaper) come up

shot() {
  if timeout 30 cutefish-screenshot "$SHOTS/$1.png" 2>>"$SHOTS/screenshot.log"; then
    echo "  screenshot: $1.png" >>"$SUMMARY"
  else
    echo "  ❌ screenshot failed (screenshot.log)" >>"$SUMMARY"
    fail=1
  fi
}

echo "- ✅ compositor and shell started (pid $COMP)" >>"$SUMMARY"
shot 00-desktop

n=1
for desktop in /usr/share/applications/cutefish-*.desktop; do
  id="$(basename "$desktop" .desktop)"
  [[ "$id" == cutefish-screenshot ]] && continue
  exec_line="$(grep -m1 '^Exec=' "$desktop" | cut -d= -f2- | sed 's/ *%[fFuUik]//g')"
  name="$(grep -m1 '^Name=' "$desktop" | cut -d= -f2-)"
  num="$(printf '%02d' "$n")"
  # shellcheck disable=SC2086  # Exec= lines are word-split by design
  setsid $exec_line >"$SHOTS/$num-$id.log" 2>&1 &
  pid=$!
  sleep 7
  if kill -0 "$pid" 2>/dev/null; then
    echo "- ✅ $name ($exec_line) is running" >>"$SUMMARY"
    shot "$num-$id"
    kill -- "-$pid" 2>/dev/null || kill "$pid" 2>/dev/null || true
  else
    wait "$pid"
    code=$?
    if [[ $code -eq 0 ]]; then
      echo "- ℹ️ $name ($exec_line) exited 0 at once (may hand off to a running instance)" >>"$SUMMARY"
    else
      echo "- ❌ $name ($exec_line) exited with $code (${num}-${id}.log)" >>"$SUMMARY"
      fail=1
    fi
  fi
  sleep 2
  n=$((n + 1))
done

if kill -0 "$COMP" 2>/dev/null; then
  echo "- ✅ compositor still running after all apps" >>"$SUMMARY"
  kill "$COMP"
else
  echo "- ❌ compositor died during the test (compositor.log)" >>"$SUMMARY"
  fail=1
fi
grep -ciE 'segmentation|core dumped|abort|fatal' "$SHOTS"/*.log | grep -v ':0$' \
  | sed 's/^/- ⚠️ crash-like lines in /' >>"$SUMMARY" || true
echo >>"$SUMMARY"
[[ $fail -eq 0 ]] && echo "**Graphical smoke test passed.**" >>"$SUMMARY" || echo "**Graphical smoke test FAILED.**" >>"$SUMMARY"
exit $fail
EOS
chmod 755 /tmp/session.sh

set +e
runuser -u kid -- env XDG_RUNTIME_DIR="$RUNDIR" HOME=/home/kid dbus-run-session -- /tmp/session.sh
rc=$?
kill "$SEATD" 2>/dev/null || true
set -e
cat "$SHOTS/summary.md"
exit $rc
