#!/usr/bin/env bash
# Unit test for iso/overlay/usr/libexec/anduish-default-session, which gives
# Cutefish to every login user that hasn't chosen a session yet. Runs as root
# inside a throwaway container (it writes to /etc and /var); tests/unit.sh
# starts it.

set -uo pipefail
# shellcheck source=tests/lib.sh
. /repo/tests/lib.sh
SCRIPT=/repo/iso/overlay/usr/libexec/anduish-default-session
DIR=/var/lib/AccountsService/users
SESSION_FILE=/usr/share/wayland-sessions/cutefish-wayland.desktop

run() { sh "$SCRIPT"; }
file_is() { [[ -f $DIR/$1 && "$(cat "$DIR/$1")" == "$2" ]]; }

mkdir -p "$(dirname "$SESSION_FILE")"
: >"$SESSION_FILE"
# Ubuntu's container image comes with a user "ubuntu" at UID 1000.
userdel -r ubuntu >/dev/null 2>&1 || true
useradd -m -u 1000 alice
useradd -m -u 1001 bob
useradd -m -u 1002 carol
useradd -m -u 1003 dave
useradd -m -u 1004 erin
useradd -M -u 1005 -s /usr/sbin/nologin svc
useradd -r -m sysuser
useradd -M -u 60000 nobody2
mkdir -p "$DIR"
printf '[User]\nLanguage=en_US.UTF-8\n' >"$DIR/bob"
printf '[User]\nSession=gnome\n' >"$DIR/carol"
printf '[User]\nSession=\nIcon=/x.png\n' >"$DIR/dave"
printf '[InputSource0]\nxkb=us\n' >"$DIR/erin"

section "anduish-default-session"
run

check "a user with no AccountsService file gets Cutefish" file_is alice "$(printf '[User]\nSession=cutefish-wayland')"
check "the file is private (600), as AccountsService keeps it" test "$(stat -c %a "$DIR/alice")" = 600
check "a [User] section without Session= gets one, other keys kept" \
  file_is bob "$(printf '[User]\nSession=cutefish-wayland\nLanguage=en_US.UTF-8')"
check "a user who chose GNOME keeps GNOME" file_is carol "$(printf '[User]\nSession=gnome')"
check "an empty Session= is replaced" file_is dave "$(printf '[User]\nSession=cutefish-wayland\nIcon=/x.png')"
check "a file without [User] gets a [User] section added" \
  file_is erin "$(printf '[InputSource0]\nxkb=us\n[User]\nSession=cutefish-wayland')"
check "nologin accounts are skipped" test ! -e "$DIR/svc"
check "system accounts are skipped" test ! -e "$DIR/sysuser"
check "UIDs from 60000 up are skipped" test ! -e "$DIR/nobody2"

before="$(cat "$DIR"/* | md5sum)"
run
check "running it again changes nothing" test "$(cat "$DIR"/* | md5sum)" = "$before"

rm -f "$SESSION_FILE" "$DIR/alice"
run
check "with Cutefish removed it does nothing" test ! -e "$DIR/alice"

summary
