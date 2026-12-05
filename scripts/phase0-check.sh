#!/usr/bin/env bash
# phase0-check.sh: run inside a throwaway container of anduish/anduinos-tools.
# Reports versions, build-dep availability and what installing the runtime
# deps would add, remove or replace. Changes nothing outside the container.
#
# Usage (on the VM):
#   docker run --rm -v "$PWD/phase0:/phase0" anduish/anduinos-tools:2.0.6 \
#     bash /phase0/phase0-check.sh /phase0/build-deps.txt /phase0/runtime-deps.txt

set -euo pipefail

# Normalise the lists (they may be written on Windows with CRLF endings).
BUILD_DEPS="$(mktemp)"
RUNTIME_DEPS="$(mktemp)"
tr -d '\r' <"$1" >"$BUILD_DEPS"
tr -d '\r' <"$2" >"$RUNTIME_DEPS"

apt-get update -qq

section() { printf '\n## %s\n\n' "$*"; }
candidate() { apt-cache policy "$1" 2>/dev/null | awk '/Candidate:/ { print $2 }'; }
installed() { dpkg-query -W -f='${Version}' "$1" 2>/dev/null || true; }

section "Upstream minimum versions (candidate in AnduinOS 2.0 LTS)"
printf '| What | Package | Need | Candidate | Installed |\n|---|---|---|---|---|\n'
while read -r what pkg need; do
  printf '| %s | %s | %s | %s | %s |\n' "$what" "$pkg" "$need" "$(candidate "$pkg")" "$(installed "$pkg")"
done <<'EOF'
Wayland libwayland-dev >=1.23
wayland-protocols wayland-protocols >=1.39
PipeWire libpipewire-0.3-dev >=0.3.65
CMake cmake >=3.22
GCC g++ C++20
Clang clang any
libmpv libmpv-dev >=0.35
Qt6 qt6-base-dev 6.x
msgfmt gettext any
Zig zig (from-release-only)
Rust cargo (computer-use-only)
EOF

section "Build dependencies with no candidate (need a name mapping)"
missing=0
while read -r line; do
  [[ -z "$line" ]] && continue
  ok=0
  IFS='|' read -ra alts <<<"$line"
  for a in "${alts[@]}"; do
    a="$(echo "$a" | xargs)"
    a="${a%%:*}"
    if [[ -n "$(candidate "$a")" && "$(candidate "$a")" != "(none)" ]]; then ok=1; break; fi
    # virtual packages: provided by something?
    if apt-cache showpkg "$a" 2>/dev/null | awk '/^Reverse Provides:/ {f=1; next} f && NF {found=1} END {exit !found}'; then ok=1; break; fi
  done
  if [[ $ok -eq 0 ]]; then echo "- \`$line\`"; missing=$((missing + 1)); fi
done <"$BUILD_DEPS"
[[ $missing -eq 0 ]] && echo "None: every build dependency resolves by its Debian name."

section "Simulated install of all build dependencies"
mapfile -t bd < <(sed -E 's/ \|.*//; s/:any//' "$BUILD_DEPS" | grep -v '^$')
if out="$(apt-get install -s --no-install-recommends "${bd[@]}" 2>&1)"; then
  echo "Resolves. New packages: $(grep -c '^Inst' <<<"$out"), removals: $(grep -c '^Remv' <<<"$out")"
else
  echo '```'; tail -25 <<<"$out"; echo '```'
fi

section "Runtime dependencies (excluding cutefish-*) vs the installed system"
mapfile -t rd < <(grep -v '^cutefish-' "$RUNTIME_DEPS" | grep -v '^$')
printf '| Dependency | Installed | Candidate |\n|---|---|---|\n'
for line in "${rd[@]}"; do
  first="$(echo "${line%%|*}" | xargs)"
  printf '| %s | %s | %s |\n' "$line" "$(installed "$first")" "$(candidate "$first")"
done
mapfile -t rd_first < <(printf '%s\n' "${rd[@]}" | sed -E 's/ \|.*//')
section "Simulated install of runtime deps WITH Recommends (what the laptop would get)"
if out="$(apt-get install -s "${rd_first[@]}" 2>&1)"; then
  echo "Removals / replacements (must be empty):"
  echo '```'; grep -E '^Remv' <<<"$out" || echo "(none)"; echo '```'
  echo "New packages:"
  echo '```'; grep -E '^Inst' <<<"$out" | awk '{print $2}' | tr '\n' ' '; echo; echo '```'
else
  echo '```'; tail -25 <<<"$out"; echo '```'
fi

section "Specific conflicts to check"
for p in power-profiles-daemon tuned tuned-ppd gdm3 xdg-desktop-portal xdg-desktop-portal-gnome xdg-desktop-portal-gtk pipewire wireplumber packagekit firefox-anduinos malcontent gnome-console gnome-terminal ptyxis plymouth-anduinos; do
  printf -- '- %s: installed=%s candidate=%s\n' "$p" "$(installed "$p")" "$(candidate "$p")"
done
echo
echo "Firefox policy files present:"
echo '```'
ls -la /etc/firefox/policies/ 2>&1 || true
dpkg -S /etc/firefox/policies/policies.json 2>&1 || true
echo '```'
echo "x-terminal-emulator alternatives:"
echo '```'
update-alternatives --display x-terminal-emulator 2>&1 | head -10 || true
echo '```'
echo "Portals config:"
echo '```'
ls /usr/share/xdg-desktop-portal/ 2>&1 || true
echo '```'
echo "Wayland sessions:"
echo '```'
ls /usr/share/wayland-sessions/ 2>&1 || true
echo '```'
