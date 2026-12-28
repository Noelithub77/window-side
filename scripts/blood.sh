#!/usr/bin/env bash
# Runs the pinned Blood toolchain on this project. Used by ./ops, the installer and the Arch package.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
version=$(sed -n 's/^ *toolchain: "\(.*\)"$/\1/p' "$root/workspace.blood")
case "${1:---help}" in
  setup|check|test|build) ;;
  *) echo 'Usage: scripts/blood.sh setup|check|test|build   (build writes target/ws)' >&2; exit 2 ;;
esac
export PATH="$PATH:$HOME/.blood/bin"
command -v blood >/dev/null || {
  echo "Blood $version is needed. Read, then run its installer:" >&2
  echo "  https://raw.githubusercontent.com/anomalyco/blood/v$version/tools/install/install.sh --version $version" >&2
  exit 1
}
# The window's libraries are optional to the linker, so a missing one would only show when the app opens.
libraries=(wayland-client xkbcommon xcb xcb-randr harfbuzz fontconfig freetype2)
# The interface library embeds its shaders with #embed, which needs clang 19. Debian and Ubuntu keep newer ones beside the default.
has_clang() { command -v clang >/dev/null && (( $(clang -dumpversion | cut -d. -f1) >= 19 )); }
if ! has_clang && [[ -x /usr/lib/llvm-19/bin/clang ]]; then export PATH="/usr/lib/llvm-19/bin:$PATH"; fi
if ! has_clang || ! pkg-config --exists "${libraries[@]}"; then
  echo 'Missing build packages. Install with:' >&2
  bash "$root/scripts/system-deps.sh" --build >&2
  exit 1
fi
bash "$root/scripts/blood-setup.sh" >&2
cd "$root"
# Blood's own packages, pinned by commit and hash in package.lock. Instant once they are cached.
blood pkg fetch >&2
case "$1" in
  setup) blood --version ;;
  # One after the other: check and lint share the store and refuse to overlap.
  check) blood check --all-errors; blood lint app ;;
  test) blood test ;;
  build)
    mkdir -p target
    # Replaced in one step, so a running copy keeps its own file.
    blood build ws.main -o target/ws.new >&2
    mv -f target/ws.new target/ws ;;
esac
