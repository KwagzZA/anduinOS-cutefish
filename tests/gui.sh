#!/usr/bin/env bash
# gui.sh: graphical smoke test. Installs the packages in a fresh container,
# starts the Cutefish compositor and shell on a DRM device, opens every
# Cutefish app, screenshots each and checks nothing crashed
# (scripts/gui-smoke.sh does the work).
#
# The DRM device must be free: a VM's virtual GPU (bochs-drm, virtio-gpu) or
# the kernel's virtual KMS driver (`sudo modprobe vkms`). Never point it at the
# GPU your own desktop is running on.
#
# Usage: GUI_DRM_DEVICE=/dev/dri/card0 tests/gui.sh <dir-with-debs>
# Needs: Docker, the anduish/anduinos-tools image, network access (apt).
#        About 5 minutes, 6 GB memory.

set -uo pipefail
# shellcheck source=tests/lib.sh
. "$(dirname "$0")/lib.sh"
DEBS="$(cd "${1:?usage: tests/gui.sh <dir-with-debs>}" && pwd)"

section "gui"
if [[ -z ${GUI_DRM_DEVICE:-} ]]; then
  skip "GUI_DRM_DEVICE not set (a free DRM device, e.g. a VM's /dev/dri/card0)"
  summary
  exit
fi
[[ -c $GUI_DRM_DEVICE ]] || { bad "$GUI_DRM_DEVICE is not a device"; summary; exit; }
need_docker
IMG="$(tools_image)" || exit 2
OUT="$(results_dir gui)"

# gui-smoke.sh expects the device at /dev/dri/card0 inside the container.
if docker run --rm --name "anduish-test-gui-$$" --memory 6g --user root \
  --device "$GUI_DRM_DEVICE:/dev/dri/card0" \
  -v "$DEBS:/debs:ro" -v "$OUT:/shots" -v "$ROOT:/repo:ro" \
  "$IMG" bash /repo/scripts/gui-smoke.sh >"$OUT/run.log" 2>&1; then
  ok "desktop and every app started, screenshots in $OUT"
else
  bad "graphical smoke test ($OUT/summary.md, $OUT/run.log)"
fi
summary
