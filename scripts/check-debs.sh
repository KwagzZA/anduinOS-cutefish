#!/usr/bin/env bash
# check-debs.sh: package checks, run as root inside a FRESH throwaway container
# of anduish/anduinos-tools (never one used for building).
#
#   docker run --rm -v <out-dir>:/debs:ro -v <report-dir>:/report \
#     anduish/anduinos-tools:<ver> bash /repo/scripts/check-debs.sh
#
# Writes /report/checks.md (summary) and detail files. Exit status is non-zero
# if any hard check fails: a file collision, a removed/replaced package, a
# missing library, a changed GNOME default, or files left after purge.

# shellcheck disable=SC2015  # `test && pass || fail`: pass only appends a line and can't fail
set -euo pipefail

DEBS=/debs
R=/report
mkdir -p "$R"
FAIL=0
fail() { echo "- ❌ $*" >>"$R/checks.md"; FAIL=1; }
pass() { echo "- ✅ $*" >>"$R/checks.md"; }
note() { echo "- ℹ️ $*" >>"$R/checks.md"; }

mapfile -t PKGS < <(find "$DEBS" -maxdepth 1 -name '*.deb' | sort)
[[ ${#PKGS[@]} -gt 0 ]] || { echo "no .deb files in $DEBS" >&2; exit 1; }
mapfile -t NAMES < <(for d in "${PKGS[@]}"; do dpkg-deb -f "$d" Package; done)

echo "# Package checks ($(date -u +%F\ %TZ))" >"$R/checks.md"
echo >>"$R/checks.md"
note "${#PKGS[@]} packages: ${NAMES[*]}"

export DEBIAN_FRONTEND=noninteractive
printf '#!/bin/sh\nexit 101\n' >/usr/sbin/policy-rc.d
chmod +x /usr/sbin/policy-rc.d
# Containers only: these AnduinOS updates run grub-probe, which needs a real
# boot disk, so they can't install here. A real computer updates them normally.
apt-mark hold anduinos-boot-tools anduinos-btrfs-snapshots-manager >/dev/null 2>&1 || true
apt-get update -qq
# Bring the image up to date first (like a laptop that has had its updates), so
# the before/after comparisons only show what our packages change.
apt-get dist-upgrade -y -qq >/dev/null
apt-file update >/dev/null 2>&1 || true

# 1. lintian
lintian --no-tag-display-limit "${PKGS[@]}" >"$R/lintian.txt" 2>&1 || true
le="$(grep -c '^E:' "$R/lintian.txt" || true)"
lw="$(grep -c '^W:' "$R/lintian.txt" || true)"
if [[ "$le" -eq 0 ]]; then pass "lintian: 0 errors, $lw warnings (lintian.txt)"; else fail "lintian: $le errors, $lw warnings (lintian.txt)"; fi

# 2. File collisions with AnduinOS/Ubuntu packages, installed or not.
: >"$R/files.txt"
for d in "${PKGS[@]}"; do
  dpkg-deb --fsys-tarfile "$d" | tar -t | grep -v '/$' | sed 's#^\./#/#' >>"$R/files.txt"
done
sort -u -o "$R/files.txt" "$R/files.txt"
own_re="^($(IFS='|'; echo "${NAMES[*]}")):"
# installed system
xargs -a "$R/files.txt" -d '\n' dpkg -S 2>/dev/null | grep -vE "$own_re" >"$R/collisions-installed.txt" || true
# whole archive (Contents indices of every APT source)
sed 's#^/##' "$R/files.txt" >/tmp/paths
apt-file search --fixed-string --from-file /tmp/paths 2>/dev/null \
  | grep -vE "$own_re" | awk -F': ' 'NR==FNR { want["/" $0]; next } ($2 in want)' /tmp/paths - \
  >"$R/collisions-archive.txt" || true
ci="$(wc -l <"$R/collisions-installed.txt")"
ca="$(wc -l <"$R/collisions-archive.txt")"
if [[ "$ci" -eq 0 && "$ca" -eq 0 ]]; then
  pass "no file collisions ($(wc -l <"$R/files.txt") files checked against the installed system and the whole archive)"
else
  fail "file collisions: $ci with installed packages, $ca with archive packages (collisions-*.txt)"
fi

# Files that can affect other sessions, for review.
grep -E '^/(etc/|usr/lib/systemd/user/|usr/lib/environment\.d/|usr/share/xdg-desktop-portal/|usr/share/glib-2\.0/schemas/.*override|usr/lib/udev/|usr/lib/systemd/system/|usr/share/dbus-1/services/|usr/share/applications/mimeapps|usr/share/polkit-1/)' \
  "$R/files.txt" >"$R/system-wide-files.txt" || true
note "$(wc -l <"$R/system-wide-files.txt") system-wide files to review (system-wide-files.txt)"

# 3. Install: must remove or replace nothing.
dpkg-query -W -f='${Package}\n' | sort >/tmp/before-pkgs
find /usr /etc -xdev \( -type f -o -type l \) 2>/dev/null | sort >/tmp/before-files
alt_term_before="$(update-alternatives --query x-terminal-emulator | awk '/^Value:/ {print $2}')"
alt_sess_before="$(update-alternatives --query x-session-manager 2>/dev/null | awk '/^Value:/ {print $2}')"

apt-get install -s "${PKGS[@]}" >"$R/install-sim.txt" 2>&1 || { fail "install does not resolve (install-sim.txt)"; }
if grep -qE '^Remv' "$R/install-sim.txt"; then
  fail "install would remove: $(grep -E '^Remv' "$R/install-sim.txt" | awk '{print $2}' | tr '\n' ' ')"
else
  pass "install removes/replaces nothing"
fi
if apt-get install -y "${PKGS[@]}" >"$R/install.txt" 2>&1; then pass "install succeeded"; else fail "install failed (install.txt)"; fi
if apt-get check >/dev/null 2>&1 && [[ -z "$(dpkg --audit)" ]]; then pass "no broken or half-configured packages"; else fail "broken packages after install"; fi

# 4. Libraries
: >"$R/ldd-missing.txt"
for d in "${PKGS[@]}"; do
  dpkg -L "$(dpkg-deb -f "$d" Package)" | while read -r f; do
    [[ -f "$f" && ! -L "$f" ]] || continue
    [[ "$(od -An -tx1 -N4 "$f" 2>/dev/null | tr -d ' ')" == 7f454c46 ]] || continue
    ldd "$f" 2>/dev/null | grep 'not found' | sed "s#^#$f: #" >>"$R/ldd-missing.txt" || true
  done
done
if [[ ! -s "$R/ldd-missing.txt" ]]; then pass "ldd: no missing libraries"; else fail "ldd: $(wc -l <"$R/ldd-missing.txt") missing (ldd-missing.txt)"; fi

# 5. GNOME's defaults unchanged
alt_term_after="$(update-alternatives --query x-terminal-emulator | awk '/^Value:/ {print $2}')"
alt_sess_after="$(update-alternatives --query x-session-manager 2>/dev/null | awk '/^Value:/ {print $2}')"
[[ "$alt_term_after" == "$alt_term_before" ]] && pass "x-terminal-emulator still $alt_term_after" || fail "x-terminal-emulator changed: $alt_term_before -> $alt_term_after"
[[ "$alt_sess_after" == "$alt_sess_before" ]] && pass "x-session-manager still ${alt_sess_after:-unset}" || fail "x-session-manager changed: ${alt_sess_before:-unset} -> $alt_sess_after"
ls /usr/share/wayland-sessions/ >"$R/sessions.txt"
grep -q '^cutefish' "$R/sessions.txt" && pass "Wayland session shipped: $(grep '^cutefish' "$R/sessions.txt")" || fail "no Cutefish Wayland session file"
grep -qx gnome.desktop "$R/sessions.txt" && pass "GNOME session still present" || fail "GNOME session file missing"
if [[ -e /etc/apt/sources.list.d/cutefish-reef.sources ]]; then fail "Reef APT source installed"; else pass "no Cutefish/Reef APT source added"; fi
for p in cutefish-computer-use cutefish-plymouth-theme; do
  if dpkg-query -W "$p" >/dev/null 2>&1; then fail "$p got installed"; fi
done
pass "cutefish-computer-use, cutefish-plymouth-theme not installed"
# cutefish-dm is shipped but must not take over from GDM by being installed.
dm="$(readlink /etc/systemd/system/display-manager.service 2>/dev/null || echo none)"
if [[ "$dm" == *cutefish-dm* ]]; then
  fail "installing made cutefish-dm the display manager ($dm)"
else
  pass "display manager unchanged by install ($dm)"
fi

# 6. Smoke: non-GUI binaries start
: >"$R/smoke.txt"
for d in "${PKGS[@]}"; do
  dpkg -L "$(dpkg-deb -f "$d" Package)" | { grep -E '^/usr/bin/' || true; } | while read -r b; do
    out="$(timeout 5 "$b" --version 2>&1 </dev/null | head -1)" && echo "OK   $b: $out" >>"$R/smoke.txt" \
      || echo "--   $b: exit $? ${out:0:100}" >>"$R/smoke.txt"
  done
done
note "smoke --version: $(grep -c '^OK' "$R/smoke.txt" || true) started cleanly, $(grep -c '^--' "$R/smoke.txt" || true) need a display or don't take --version (smoke.txt)"

# 7. Purge: no stray files, nothing AnduinOS had goes missing
apt-get purge -y "${NAMES[@]}" >"$R/purge.txt" 2>&1 || fail "purge failed (purge.txt)"
apt-get autoremove -y --purge >>"$R/purge.txt" 2>&1 || true
dpkg-query -W -f='${Package}\n' | sort >/tmp/after-pkgs
find /usr /etc -xdev \( -type f -o -type l \) 2>/dev/null | sort >/tmp/after-files
comm -23 /tmp/before-pkgs /tmp/after-pkgs >"$R/purge-missing-pkgs.txt"
comm -13 /tmp/before-files /tmp/after-files | grep -vE '^/etc/ld\.so\.cache$|^/usr/share/icons/.*/icon-theme\.cache$|^/usr/lib/python3/.*__pycache__|^/etc/apt/|^/usr/share/info/dir' >"$R/purge-stray-files.txt" || true
[[ ! -s "$R/purge-missing-pkgs.txt" ]] && pass "after purge, every original package is still installed" || fail "purge removed original packages (purge-missing-pkgs.txt)"
[[ ! -s "$R/purge-stray-files.txt" ]] && pass "after purge, no stray files under /usr or /etc" || fail "$(wc -l <"$R/purge-stray-files.txt") stray files after purge (purge-stray-files.txt)"
for dir in /Applications /Volumes; do [[ -e "$dir" ]] && fail "$dir left after purge"; done

echo >>"$R/checks.md"
if [[ $FAIL -eq 0 ]]; then echo "**All hard checks passed.**" >>"$R/checks.md"; else echo "**Some hard checks FAILED.**" >>"$R/checks.md"; fi
cat "$R/checks.md"
exit $FAIL
