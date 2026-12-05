#!/usr/bin/env bash
# install.sh: install the Cutefish desktop on AnduinOS 2.0 from the .deb files
# in this folder. GNOME stays installed and selectable at the login screen.
#
# Usage (in a terminal, in this folder):   bash install.sh

set -euo pipefail
cd "$(dirname "$0")"

say() { printf '\n\033[1m%s\033[0m\n' "$*"; }
die() { printf '\n\033[31mStopped: %s\033[0m\n' "$*" >&2; exit 1; }

# 1. Right system?
# shellcheck source=/dev/null  # the running system's, not in this tree
. /etc/os-release
[[ "${NAME:-}" == AnduinOS && "${VERSION_ID:-}" == 2.0* ]] \
  || die "this is for AnduinOS 2.0; this system is ${PRETTY_NAME:-unknown}"
[[ "$(dpkg --print-architecture)" == amd64 ]] || die "this is for amd64 (64-bit PC) only"

# 2. Files intact?
say "Checking the package files"
sha256sum --quiet -c SHA256SUMS || die "a package file is damaged; download it again"
mapfile -t DEBS < <(ls ./*.deb)
echo "${#DEBS[@]} packages OK"

# 3. Restore point.
say "Before installing: take a snapshot"
echo "Open AnduinOS's snapshot manager (Disk Snapshots / btrfs) and take a snapshot now,"
echo "so you can roll the whole system back if anything goes wrong."
read -r -p "Have you taken a snapshot (or want to continue without one)? [y/N] " ok
[[ "$ok" == [yY]* ]] || die "no changes made"

# 4. Up to date first, then install. apt fetches the dependencies itself and
#    refuses (it asks first) if anything would be removed.
say "Updating AnduinOS"
sudo apt-get update
sudo apt-get -y full-upgrade

say "Checking that installing Cutefish removes nothing"
if sudo apt-get install -s "${DEBS[@]}" | grep -E '^Remv'; then
  die "installing would remove the packages above; nothing was changed. Please report this output."
fi

say "Installing Cutefish"
sudo apt-get install -y "${DEBS[@]}"

# 5. Check.
[[ -e /usr/share/wayland-sessions/cutefish-wayland.desktop ]] || die "the Cutefish session file is missing"
[[ -e /usr/share/wayland-sessions/gnome.desktop ]] || echo "warning: the GNOME session file is missing"

say "Done."
cat <<'EOF'
Next:
  1. Log out (or restart).
  2. On the login screen, click the name of the account that will use
     Cutefish, then the gear/menu button in the corner, and choose
     "Cutefish (Wayland)".
  3. Log in. The login screen remembers this choice next time.

To go back to the normal AnduinOS desktop, choose "GNOME" in the same menu.
To remove Cutefish completely: bash uninstall.sh
EOF
