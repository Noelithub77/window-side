#!/usr/bin/env bash
# Shared by source installs and release archives, before ws can load its window libraries.
set -euo pipefail
mode=${1:---help}
case "$mode" in --runtime|--build|--help) ;; *) echo 'Usage: system-deps.sh --runtime|--build [--install]' >&2; exit 2 ;; esac
if [[ "$mode" == --help ]]; then
  echo 'Print required system packages; --install uses the native package manager. No VM or boot configuration changes.'
  exit 0
fi
source /etc/os-release
family="${ID:-} ${ID_LIKE:-}"
# The window draws with Vulkan. Arch has one driver package per card maker, so there only the loader is listed.
case " $family " in
  *' arch '*|*' archlinux '*) manager=pacman; args=(-S --needed --noconfirm)
    packages=(wayland libxkbcommon libxcb harfbuzz fontconfig freetype2 vulkan-icd-loader)
    build=(base-devel clang git curl unzip) ;;
  *' debian '*|*' ubuntu '*) manager=apt-get; args=(install -y)
    packages=(libwayland-client0 libxkbcommon0 libxcb1 libxcb-randr0 libharfbuzz0b libfontconfig1 libfreetype6 libvulkan1 mesa-vulkan-drivers)
    build=(clang-19 git pkg-config curl unzip libwayland-dev libxkbcommon-dev libxcb1-dev libxcb-randr0-dev libharfbuzz-dev libfontconfig-dev libfreetype-dev) ;;
  *' fedora '*|*' rhel '*) manager=dnf; args=(install -y)
    packages=(libwayland-client libxkbcommon libxcb harfbuzz fontconfig freetype vulkan-loader mesa-vulkan-drivers)
    build=(clang git pkgconf-pkg-config curl unzip wayland-devel libxkbcommon-devel libxcb-devel harfbuzz-devel fontconfig-devel freetype-devel) ;;
  *) echo 'Install Wayland, xkbcommon, xcb, HarfBuzz, Fontconfig, FreeType and a Vulkan driver using your package manager.' >&2; exit 1 ;;
esac
if [[ "$mode" == --build ]]; then packages+=("${build[@]}"); fi
if [[ "${2:-}" == --install ]]; then
  if (( EUID == 0 )); then exec "$manager" "${args[@]}" "${packages[@]}"; fi
  exec sudo "$manager" "${args[@]}" "${packages[@]}"
fi
printf 'sudo %q' "$manager"
printf ' %q' "${args[@]}" "${packages[@]}"
printf '\n'
