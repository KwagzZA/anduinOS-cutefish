#!/usr/bin/env bash
# make-release.sh: pack one build into the download for AnduinOS users:
#
#   anduish-cutefish-<build-id>-amd64.tar.gz   (and its .sha256)
#     anduish-cutefish-<build-id>-amd64/
#       *.deb               the build's packages, without development files
#       install.sh, uninstall.sh, use-cutefish-login.sh, use-gnome-login.sh,
#       INSTALL.md, LICENSE
#       SHA256SUMS          checksums of everything above
#       SHA256SUMS.asc      with --sign: detached signature of SHA256SUMS
#       anduish.gpg         with --sign: the public key that made it
#
# Usage: scripts/make-release.sh <build-dir> <out-dir> [--sign <key-id>]
#   <build-dir>   a build's out/<build-id>/ (its name is the build ID)
#   --sign KEY    sign with this key from the GPG keyring of whoever runs it
#                 (do it on the machine that holds the key; it never leaves it)
# Needs: bash, coreutils, tar, gzip; gpg for --sign. No root, no Docker.

set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD="$(cd "${1:?usage: make-release.sh <build-dir> <out-dir> [--sign <key-id>]}" && pwd)"
OUT="${2:?usage: make-release.sh <build-dir> <out-dir> [--sign <key-id>]}"
KEY=""
if [[ ${3:-} == --sign ]]; then
  KEY="${4:?--sign needs a key id}"
elif [[ -n ${3:-} ]]; then
  echo "unknown option: $3" >&2
  exit 2
fi

NAME="anduish-cutefish-$(basename "$BUILD")-amd64"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
D="$STAGE/$NAME"
mkdir "$D"

# The build's own checksums first: a damaged package isn't released.
(cd "$BUILD" && sha256sum --quiet -c SHA256SUMS)
n=0
for deb in "$BUILD"/*.deb; do
  [[ $deb == *-dev_* || $deb == *-dbgsym_* ]] && continue
  cp "$deb" "$D/"
  n=$((n + 1))
done
[[ $n -gt 0 ]] || { echo "no packages in $BUILD" >&2; exit 1; }
install -m 755 "$HERE"/install/*.sh "$D/"
install -m 644 "$HERE/install/INSTALL.md" "$HERE/LICENSE" "$D/"

(cd "$D" && sha256sum -- * >"$STAGE/SHA256SUMS") && mv "$STAGE/SHA256SUMS" "$D/"
if [[ -n $KEY ]]; then
  gpg --batch --yes --local-user "$KEY" --armor --detach-sign --output "$D/SHA256SUMS.asc" "$D/SHA256SUMS"
  gpg --batch --yes --export "$KEY" >"$D/anduish.gpg"
  gpgv --keyring "$D/anduish.gpg" "$D/SHA256SUMS.asc" "$D/SHA256SUMS" 2>/dev/null
fi

# Same bytes for the same inputs: fixed owner, order and times.
tar -C "$STAGE" --sort=name --owner=0 --group=0 --numeric-owner \
  --mtime="@${SOURCE_DATE_EPOCH:-0}" -cf - "$NAME" | gzip -n -9 >"$OUT/$NAME.tar.gz"
(cd "$OUT" && sha256sum "$NAME.tar.gz" >"$NAME.tar.gz.sha256")

echo "$OUT/$NAME.tar.gz: $n packages${KEY:+, signed by $KEY}"
cat "$OUT/$NAME.tar.gz.sha256"
