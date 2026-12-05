#!/usr/bin/env bash
# use-cutefish-login.sh: use Cutefish's login screen (cutefish-dm) instead of
# AnduinOS's (GDM). It lists every installed desktop, GNOME included.
# GDM stays installed; use-gnome-login.sh switches back.
#
# Usage (in this folder):   bash use-cutefish-login.sh     then restart

set -euo pipefail
cd "$(dirname "$0")"
die() { printf '\n\033[31mStopped: %s\033[0m\n' "$*" >&2; exit 1; }

mapfile -t DEB < <(ls ./cutefish-dm_*.deb 2>/dev/null)
[[ ${#DEB[@]} -eq 1 ]] || die "expected one cutefish-dm_*.deb in this folder"
grep -F "$(basename "${DEB[0]}")" SHA256SUMS | sha256sum --quiet -c - || die "cutefish-dm package is damaged"
[[ -e /usr/bin/cutefish-compositor ]] || die "Cutefish isn't installed"

if sudo apt-get install -s "${DEB[0]}" | grep -E '^Remv'; then
  die "installing would remove the packages above; nothing was changed"
fi
sudo apt-get install -y "${DEB[0]}"

# Installing doesn't switch anything (the package doesn't enable its service).
sudo systemctl enable --force cutefish-dm.service
echo /usr/bin/cutefish-dm | sudo tee /etc/X11/default-display-manager >/dev/null
[[ "$(readlink /etc/systemd/system/display-manager.service)" == *cutefish-dm.service ]] \
  || die "the switch didn't take; run use-gnome-login.sh"

echo
echo "Done. Restart the computer to see the Cutefish login screen."
echo "To go back: bash use-gnome-login.sh, then restart."
