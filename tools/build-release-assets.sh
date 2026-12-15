#!/usr/bin/env bash
# build-release-assets.sh PKG_DIR ASSETS_DIR NAME - package an install folder as release assets.
set -euo pipefail
PKG=$(cd "$1" && pwd); A=$(mkdir -p "$2" && cd "$2" && pwd); NAME=$3
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
ln -s "$PKG" "$T/$NAME"; cd "$T"
IMG=$(cd "$PKG" && ls *.img | sed "s|^|$NAME/|"); REST=$(cd "$PKG" && ls -d README.md kurulum.txt nvx.cmd nvx.ps1 nvx.sh SHA256SUMS device | sed "s|^|$NAME/|")
rm -f "$A/$NAME".zip "$A/$NAME".tar.xz "$A/$NAME"-scripts.zip "$A/$NAME"-images.zip
zip -q -X -r -9 "$A/$NAME.zip" $REST $IMG
zip -q -X -r -9 "$A/$NAME-scripts.zip" $REST
zip -q -X -9 "$A/$NAME-images.zip" $IMG
tar --owner=0 --group=0 --numeric-owner --sort=name --mtime="${MTIME:-2026-12-13 00:00:00Z}" -chf - $REST $IMG | xz -T0 -6 > "$A/$NAME.tar.xz"
U="$T/check"; for k in full tar split; do rm -rf "$U"; mkdir "$U"; cd "$U"
  case $k in full) unzip -q "$A/$NAME.zip";; tar) tar -xJf "$A/$NAME.tar.xz";;
    split) unzip -q "$A/$NAME-scripts.zip"; unzip -q "$A/$NAME-images.zip";; esac
  (cd "$NAME" && sha256sum -c --quiet SHA256SUMS) && echo "$k PASS"; done
cd "$A"; sha256sum "$NAME".zip "$NAME".tar.xz "$NAME"-scripts.zip "$NAME"-images.zip *-source.tar.xz > SHA256SUMS-release.txt
cat SHA256SUMS-release.txt
