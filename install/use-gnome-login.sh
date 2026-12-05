#!/usr/bin/env bash
# use-gnome-login.sh: go back to AnduinOS's own login screen (GDM).
# Works from a text console too (Ctrl+Alt+F3) if the Cutefish login screen
# doesn't come up.
#
# Usage:   bash use-gnome-login.sh     then restart

set -euo pipefail

[[ -e /lib/systemd/system/gdm3.service ]] || { echo "GDM isn't installed" >&2; exit 1; }
sudo systemctl enable --force gdm3.service
echo /usr/sbin/gdm3 | sudo tee /etc/X11/default-display-manager >/dev/null
[[ "$(readlink /etc/systemd/system/display-manager.service)" == *gdm3.service ]] \
  || { echo "the switch didn't take" >&2; exit 1; }

echo "Done. Restart the computer to get AnduinOS's login screen back."
