#!/usr/bin/env bash
# The release test's inside half: runs as root in a fresh container of the
# AnduinOS tools image, with the build at $BUILD (/builds/<build-id>) and evidence going to /out.
# tests/release.sh starts it.
#
# Makes the release download (signed with a throwaway key), then uses it the
# way an AnduinOS user would: install.sh as an administrator (with sudo), then
# uninstall.sh. Damaged or re-signed downloads must be refused first.

set -uo pipefail
# shellcheck source=tests/lib.sh
. /repo/tests/lib.sh
export DEBIAN_FRONTEND=noninteractive
printf '#!/bin/sh\nexit 101\n' >/usr/sbin/policy-rc.d
chmod +x /usr/sbin/policy-rc.d
CONF=.config/cutefish/compositor.conf
SKEL=/etc/skel/$CONF
as_admin() { runuser -u admin -- "$@"; }
installed() { [[ $(dpkg-query -W -f='${Status}' "$1" 2>/dev/null) == 'install ok installed' ]]; }
packages() { dpkg-query -W -f='${Package} ${Status}\n' | awk '$NF == "installed" { print $1 }' | sort; }

section "release"
# Up to date first (as a computer that has had its updates), so "nothing was
# removed" compares against what install.sh's own upgrade leaves.
# Containers only: these AnduinOS updates run grub-probe, which needs a real
# boot disk, so they can't install here. A real computer updates them normally.
apt-mark hold anduinos-boot-tools anduinos-btrfs-snapshots-manager >/dev/null 2>&1 || true
{ apt-get update -qq && apt-get full-upgrade -y -qq; } >/out/prepare.log 2>&1
command -v gpg >/dev/null || apt-get install -y -qq gnupg sudo >>/out/prepare.log 2>&1
command -v sudo >/dev/null || apt-get install -y -qq sudo >>/out/prepare.log 2>&1

# Accounts: an administrator who installs, and three users who don't.
useradd -m -s /bin/bash admin
echo 'admin ALL=(ALL) NOPASSWD:ALL' >/etc/sudoers.d/admin
useradd -m -s /bin/bash kid                     # no Cutefish settings yet
useradd -m -s /bin/bash pat                     # settings, but no keyboard choice
mkdir -p /home/pat/.config/cutefish
printf '[General]\nscale=1\n' >/home/pat/$CONF
useradd -m -s /bin/bash mac                     # chose Mac-style keys
mkdir -p /home/mac/.config/cutefish
printf '[Keyboard]\nshortcutConvention=command\n' >/home/mac/$CONF
chown -R pat:pat /home/pat/.config && chown -R mac:mac /home/mac/.config
useradd -m -s /usr/sbin/nologin svc

# The download, signed with a key made just for this test.
export GNUPGHOME=/tmp/gnupg-test
mkdir -m 700 "$GNUPGHOME"
gpg --batch --pinentry-mode loopback --passphrase '' \
  --quick-gen-key 'release test <release-test@invalid>' ed25519 sign never >/out/gpg.log 2>&1
check "make-release.sh made a signed download" \
  bash -c 'bash /repo/scripts/make-release.sh "$BUILD" /tmp/rel --sign release-test@invalid >/out/make-release.log 2>&1'
FPR="$(gpg --with-colons --list-keys release-test@invalid | awk -F: '$1 == "fpr" { print $10; exit }')"
# From here on, as on a user's computer: no test keyring in the environment.
unset GNUPGHOME
NAME="anduish-cutefish-$(basename "$BUILD")-amd64"
check "the download is named after the build ($NAME.tar.gz)" test -s "/tmp/rel/$NAME.tar.gz"
mkdir /home/admin/Downloads
tar -xzf "/tmp/rel/$NAME.tar.gz" -C /home/admin/Downloads
chown -R admin:admin /home/admin/Downloads
R="/home/admin/Downloads/$NAME"
nodev() { ! compgen -G "$R/*-dev_*.deb" >/dev/null; }
check "the download has no development packages" nodev
check "the download has the scripts, INSTALL.md and LICENSE" \
  test -x "$R/install.sh" -a -x "$R/uninstall.sh" -a -f "$R/INSTALL.md" -a -f "$R/LICENSE"
before="$(packages)"

# Refusals: a copy with one package changed. First with the checksum left as
# it was, then with the checksum updated to match (the signature is not).
debs=("$R"/*.deb)
deb="$(basename "${debs[0]}")"
for case in damaged resigned; do
  T="/home/admin/Downloads/$case"
  cp -a "$R" "$T"
  printf 'x' | dd of="$T/$deb" bs=1 seek=4096 conv=notrunc status=none
  if [[ $case == resigned ]]; then
    sum="$(cd "$T" && sha256sum "$deb")"
    grep -vF " $deb" "$T/SHA256SUMS" >"$T/s" && echo "$sum" >>"$T/s" && mv "$T/s" "$T/SHA256SUMS"
  fi
  chown -R admin:admin "$T"
  as_admin bash "$T/install.sh" --yes >"/out/install-$case.log" 2>&1
  check "install.sh refuses a $case download" test $? -ne 0
done
check "the refused downloads installed nothing" bash -c '! dpkg -s cutefish-core >/dev/null 2>&1'

# Install.
as_admin bash "$R/install.sh" --yes >/out/install.log 2>&1
check "install.sh succeeds (install.log)" test $? -eq 0
check "it checked the signature and printed the key's fingerprint" grep -qx "  $FPR" /out/install.log
check "reading the key left the administrator's keyring alone" test ! -e /home/admin/.gnupg
check "Cutefish is installed" installed cutefish-desktop
check "the development package is not" bash -c '! dpkg -s cutefish-ghostty-vt-dev >/dev/null 2>&1'
gone="$(comm -23 <(echo "$before") <(packages) | tr '\n' ' ')"
check "no package was removed${gone:+ (removed: $gone)}" test -z "$gone"
check "new accounts get the Windows key" grep -qx 'shortcutConvention=pc' "$SKEL"
check "an existing account gets it, owned by that user" \
  bash -c "grep -qx 'shortcutConvention=pc' /home/kid/$CONF && [[ \$(stat -c %U /home/kid/$CONF) == kid ]]"
check "an account with other settings keeps them" \
  bash -c "grep -qx 'scale=1' /home/pat/$CONF && grep -qx 'shortcutConvention=pc' /home/pat/$CONF"
check "an account that chose Mac-style keys keeps them" \
  bash -c "grep -qx 'shortcutConvention=command' /home/mac/$CONF && ! grep -q pc /home/mac/$CONF"
check "service accounts are left alone" test ! -e /home/svc/.config/cutefish
useradd -m -s /bin/bash newbie
check "an account made after the install has it" grep -qx 'shortcutConvention=pc' "/home/newbie/$CONF"
as_admin bash "$R/install.sh" --yes >/out/install-again.log 2>&1
again=$?
once() { [[ $again -eq 0 && $(grep -c shortcutConvention "/home/kid/$CONF") -eq 1 ]]; }
check "running install.sh again works and changes no settings" once

# Uninstall.
as_admin bash "$R/uninstall.sh" >/out/uninstall.log 2>&1
check "uninstall.sh succeeds (uninstall.log)" test $? -eq 0
left="$(packages | grep -E '^(cutefish-|xdg-desktop-portal-cutefish)' | tr '\n' ' ')"
check "no Cutefish package is left${left:+ (left: $left)}" test -z "$left"
check "the Windows-key file for new accounts is gone" test ! -e "$SKEL"
lost="$(comm -23 <(echo "$before") <(packages) | tr '\n' ' ')"
check "every package from before is still installed${lost:+ (lost: $lost)}" test -z "$lost"

summary
