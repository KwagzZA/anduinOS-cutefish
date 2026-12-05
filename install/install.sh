#!/usr/bin/env bash
# install.sh: install the Cutefish desktop on AnduinOS 2.0 from the .deb files
# in this folder. GNOME stays installed and selectable at the login screen.
#
# Usage (in a terminal, in this folder):   bash install.sh [--yes]
#   --yes   don't ask: assume a snapshot was taken and set up the Windows key

set -euo pipefail
cd "$(dirname "$0")"

YES=0
for arg in "$@"; do
  case "$arg" in
    --yes) YES=1 ;;
    *) echo "unknown option: $arg" >&2; exit 2 ;;
  esac
done

say() { printf '\n\033[1m%s\033[0m\n' "$*"; }
die() { printf '\n\033[31mStopped: %s\033[0m\n' "$*" >&2; exit 1; }
# ask <question>: yes unless the answer starts with n (--yes: always yes).
ask() {
  [[ $YES -eq 1 ]] && return 0
  local a
  read -r -p "$1 [Y/n] " a
  [[ $a != [nN]* ]]
}

# 1. Right system?
# shellcheck source=/dev/null  # the running system's, not in this tree
. /etc/os-release
[[ "${NAME:-}" == AnduinOS && "${VERSION_ID:-}" == 2.0* ]] \
  || die "this is for AnduinOS 2.0; this system is ${PRETTY_NAME:-unknown}"
[[ "$(dpkg --print-architecture)" == amd64 ]] || die "this is for amd64 (64-bit PC) only"

# 2. Files intact, and ours?
say "Checking the package files"
if [[ -e SHA256SUMS.asc ]]; then
  [[ -e anduish.gpg ]] || die "SHA256SUMS.asc is here but the signing key anduish.gpg is missing"
  # In a throwaway GPG home, so nothing of the user's own GPG setup is used or changed.
  g="$(mktemp -d)"
  if ! GNUPGHOME="$g" gpgv --keyring ./anduish.gpg SHA256SUMS.asc SHA256SUMS >/dev/null 2>&1; then
    rm -rf "$g"
    die "the signature on SHA256SUMS doesn't match: these files weren't made by this project, or were changed"
  fi
  echo "Signed by the key with fingerprint:"
  { GNUPGHOME="$g" gpg --show-keys --with-colons anduish.gpg 2>/dev/null || true; } \
    | awk -F: '$1 == "fpr" { print "  " $10; exit }'
  rm -rf "$g"
  echo "It must match the fingerprint in the project's README."
else
  echo "This build isn't signed. Only use files from the project's releases page."
fi
sha256sum --quiet -c SHA256SUMS || die "a file is damaged; download it again"
# Development files aren't needed to use the desktop.
DEBS=()
for d in ./*.deb; do
  [[ -e $d && $d != *-dev_* ]] && DEBS+=("$d")
done
[[ ${#DEBS[@]} -gt 0 ]] || die "no packages in this folder"
echo "${#DEBS[@]} packages OK"

# 3. Restore point.
say "Before installing: take a snapshot"
echo "If AnduinOS offers snapshots (restore points), take one now, so you can"
echo "roll the whole system back if anything goes wrong."
if [[ $YES -eq 0 ]]; then
  read -r -p "Have you taken a snapshot (or want to continue without one)? [y/N] " ok
  [[ "$ok" == [yY]* ]] || die "no changes made"
fi

# 4. Up to date first, then install. apt fetches the dependencies itself.
say "Updating AnduinOS"
sudo apt-get update
sudo apt-get -y full-upgrade

say "Checking that installing Cutefish removes nothing"
if sudo apt-get install -s "${DEBS[@]}" | grep -E '^Remv'; then
  die "installing would remove the packages above; nothing was changed. Please report this output."
fi

say "Installing Cutefish"
sudo apt-get install -y "${DEBS[@]}"

[[ -e /usr/share/wayland-sessions/cutefish-wayland.desktop ]] || die "the Cutefish session file is missing"
[[ -e /usr/share/wayland-sessions/gnome.desktop ]] || echo "warning: the GNOME session file is missing"

# 5. Windows key. Cutefish opens its app list with the Windows key only in its
#    "pc" shortcut convention, a per-user setting (default: Mac-style).
CONF=.config/cutefish/compositor.conf
# set_pc_keys <file>: add shortcutConvention=pc unless the file already chooses.
set_pc_keys() {
  local f="$1"
  grep -q '^shortcutConvention=' "$f" 2>/dev/null && return 0
  if grep -q '^\[Keyboard\]' "$f" 2>/dev/null; then
    sed -i '/^\[Keyboard\]/a shortcutConvention=pc' "$f"
  else
    [[ -s $f ]] && echo >>"$f"
    printf '[Keyboard]\nshortcutConvention=pc\n' >>"$f"
  fi
}
say "Windows key"
if ask "Open Cutefish's app list with the Windows key, as in Windows and GNOME (for every account on this computer)?"; then
  # New accounts: this exact file in /etc/skel; uninstall.sh removes it only
  # while it's still exactly this.
  if [[ ! -e /etc/skel/$CONF ]]; then
    printf '[Keyboard]\nshortcutConvention=pc\n' | sudo install -D -m 644 /dev/stdin "/etc/skel/$CONF"
  fi
  # Existing accounts: login users with a home folder. Written as that user, so
  # nothing in their home ends up owned by root.
  while IFS=: read -r user _ uid _ _ home shell; do
    [[ $uid -ge 1000 && $uid -lt 60000 && -d $home ]] || continue
    [[ $shell == */nologin || $shell == */false ]] && continue
    # shellcheck disable=SC2016  # $1 and $2 belong to the inner bash
    sudo -u "$user" bash -c "$(declare -f set_pc_keys)"'; mkdir -p "$1/.config/cutefish" && set_pc_keys "$1/$2"' \
      _ "$home" "$CONF" && echo "  $user"
  done < <(getent passwd)
else
  echo "Left as Cutefish's default (Mac-style shortcuts). To change it later, run bash install.sh again."
fi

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
