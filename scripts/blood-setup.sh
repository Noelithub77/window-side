#!/usr/bin/env bash
# Fetches the static wgpu-native library the Blood window links, checked against a pinned hash.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
version=v29.0.1.1
sum=95a4d90c071005a98d03eab348beaa6b07e16eb00d1dcdb9f8348f75eb97ec5a
lib=$root/third_party/blood-ui/wgpu/lib/libwgpu_native.a
[[ -s "$lib" ]] && { echo "wgpu-native is ready"; exit 0; }
[[ "$(uname -m)" == x86_64 ]] || { echo 'Only x86_64 Linux is supported' >&2; exit 1; }
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
curl -fsSL --retry 5 --retry-all-errors --connect-timeout 10 -o "$work/wgpu.zip" "https://github.com/gfx-rs/wgpu-native/releases/download/$version/wgpu-linux-x86_64-release.zip"
echo "$sum  $work/wgpu.zip" | sha256sum --check --quiet
unzip -q "$work/wgpu.zip" lib/libwgpu_native.a -d "$work"
install -Dm644 "$work/lib/libwgpu_native.a" "$lib"
echo "wgpu-native $version is ready"
