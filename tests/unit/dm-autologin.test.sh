#!/usr/bin/env bash
# Unit test for iso/overlay/usr/libexec/anduish-dm-autologin, which copies the
# automatic login AnduinOS writes for GDM into cutefish-dm's config at boot.
# Runs as root inside a throwaway container (it writes to /etc); tests/unit.sh
# starts it.

set -uo pipefail
# shellcheck source=tests/lib.sh
. /repo/tests/lib.sh
SCRIPT=/repo/iso/overlay/usr/libexec/anduish-dm-autologin
CONF=/etc/cutefish-dm.conf
GDM=/etc/gdm3/custom.conf
MARK='# Written by /usr/libexec/anduish-dm-autologin from /etc/gdm3/custom.conf.'

useradd -m live
mkdir -p /etc/gdm3
run() { sh "$SCRIPT"; }
gdm() { printf '%b' "$1" >"$GDM"; }
conf_is() { [[ -f $CONF && "$(cat "$CONF")" == "$1" ]]; }
no_conf() { [[ ! -e $CONF ]]; }

section "anduish-dm-autologin"

gdm '[daemon]\nAutomaticLoginEnable=true\nAutomaticLogin=live\n\n[security]\n'
run
check "GDM autologin for an existing user is copied" \
  conf_is "$(printf '%s\n[Autologin]\nUser=live\nSession=cutefish-wayland' "$MARK")"
check "the config is world-readable (644)" test "$(stat -c %a "$CONF")" = 644

gdm '[daemon]\nAutomaticLoginEnable = true\nAutomaticLogin = live\n'
run
check "spaces around = are accepted" conf_is "$(printf '%s\n[Autologin]\nUser=live\nSession=cutefish-wayland' "$MARK")"

gdm '[daemon]\nAutomaticLoginEnable=false\n# AutomaticLogin=live\n'
run
check "autologin turned off in GDM removes ours" no_conf

gdm '[daemon]\nAutomaticLoginEnable=true\nAutomaticLogin=ghost\n'
run
check "a user that doesn't exist gets no autologin" no_conf

gdm '[daemon]\nAutomaticLoginEnable=true\n#AutomaticLogin=live\n'
run
check "a commented-out user is ignored" no_conf

gdm '[security]\nAutomaticLogin=live\n[daemon]\nAutomaticLoginEnable=true\n'
run
check "keys outside [daemon] are ignored" no_conf

rm -f "$GDM"
run
check "no GDM config: no autologin" no_conf

AS=/var/lib/AccountsService/users
mkdir -p "$AS" /usr/share/wayland-sessions /usr/share/xsessions
touch /usr/share/wayland-sessions/gnome.desktop /usr/share/xsessions/xfce.desktop
autologin_as() { conf_is "$(printf '%s\n[Autologin]\nUser=live\nSession=%s' "$MARK" "$1")"; }
gdm '[daemon]\nAutomaticLoginEnable=true\nAutomaticLogin=live\n'

printf '[User]\nSession=gnome\n' >"$AS/live"
run
check "the account's saved desktop (GNOME) is used" autologin_as gnome

printf '[User]\nSession=xfce\n' >"$AS/live"
run
check "a saved X11 desktop is used" autologin_as xfce

printf '[User]\nSession=removed-desktop\n' >"$AS/live"
run
check "a saved desktop that isn't installed falls back to Cutefish" autologin_as cutefish-wayland

printf '[User]\nSession=../../tmp/x\n' >"$AS/live"
run
check "a saved desktop name with a path falls back to Cutefish" autologin_as cutefish-wayland

printf '[User]\nLanguage=en_ZA\n' >"$AS/live"
run
check "an account with no saved desktop gets Cutefish" autologin_as cutefish-wayland
rm -f "$AS/live" "$CONF"

printf '[Greeter]\nVt=1\n' >"$CONF"
gdm '[daemon]\nAutomaticLoginEnable=true\nAutomaticLogin=live\n'
run
check "a cutefish-dm.conf written by someone else is left alone" conf_is "$(printf '[Greeter]\nVt=1')"
rm -f "$CONF"

run
gdm '[daemon]\nAutomaticLoginEnable=false\n'
run
check "turning autologin off again removes our earlier config" no_conf

summary
