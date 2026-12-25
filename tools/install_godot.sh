#!/usr/bin/env bash
# Installs Godot and its Android export template on a Linux build machine.
# To move to a newer Godot, change the version and both checksums, which are in
# SHA512-SUMS.txt on Godot's GitHub release.
set -euo pipefail

version=4.8
editor_sha=3b56f9fe8f0ea24c9af9ed820d6f7897664aef4aa0fba5fa8cfc2ed6022782bba1a7a1ca69b940e680b0e942b3e154c651db1609c9eb9c96f31f2fad8352193b
templates_sha=1a9f118018565249d83751c9278940b08c1c00bf5c02951a55741a122cefed497fe7178832ec3818b3887f7adab03b0e4f07b0526080325292d2a08679f7e307

url="https://github.com/godotengine/godot/releases/download/$version-stable"
bin="$HOME/godot"
templates="$HOME/.local/share/godot/export_templates/$version.stable"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

if [ ! -x "$bin/godot" ]; then
  mkdir -p "$bin"
  curl -fsSL --retry 3 -o "$tmp/godot.zip" "$url/Godot_v$version-stable_linux.x86_64.zip"
  echo "$editor_sha  $tmp/godot.zip" | sha512sum --check --quiet
  unzip -q "$tmp/godot.zip" -d "$tmp"
  mv "$tmp/Godot_v$version-stable_linux.x86_64" "$bin/godot"
fi

# Only a release needs the template, and it is a 1.3 GB download.
if [ "${1:-}" = "--with-android" ] && [ ! -f "$templates/android_release.apk" ]; then
  mkdir -p "$templates"
  curl -fsSL --retry 3 -o "$tmp/templates.tpz" "$url/Godot_v$version-stable_export_templates.tpz"
  echo "$templates_sha  $tmp/templates.tpz" | sha512sum --check --quiet
  unzip -qj "$tmp/templates.tpz" templates/android_release.apk templates/version.txt -d "$templates"
fi

"$bin/godot" --version
