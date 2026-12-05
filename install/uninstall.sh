#!/usr/bin/env bash
# uninstall.sh: remove the Cutefish desktop and everything it added that
# nothing else uses. AnduinOS's own desktop (GNOME) is left as it was.
#
# Usage:   bash uninstall.sh
# Log in to the GNOME session first (not Cutefish).

set -euo pipefail

if [[ "${XDG_CURRENT_DESKTOP:-}" == *Cutefish* ]]; then
  echo "You're in the Cutefish session. Log out, choose GNOME on the login screen, log in, then run this again." >&2
  exit 1
fi

mapfile -t PKGS < <(dpkg-query -W -f='${Package} ${Status}\n' 'cutefish-*' 'xdg-desktop-portal-cutefish' 2>/dev/null \
  | awk '$NF == "installed" { print $1 }')
if [[ ${#PKGS[@]} -eq 0 ]]; then
  echo "Cutefish isn't installed."
  exit 0
fi

echo "Removing: ${PKGS[*]}"
sudo apt-get purge -y "${PKGS[@]}"
sudo apt-get autoremove -y --purge

# install.sh's Windows-key setting for new accounts, if nobody has changed it.
SKEL=/etc/skel/.config/cutefish/compositor.conf
if [[ "$(cat "$SKEL" 2>/dev/null)" == "$(printf '[Keyboard]\nshortcutConvention=pc')" ]]; then
  sudo rm -f "$SKEL"
  sudo rmdir --ignore-fail-on-non-empty /etc/skel/.config/cutefish /etc/skel/.config 2>/dev/null || true
fi
echo
echo "Cutefish removed. Users who last used it will get GNOME at their next login."
