#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
fixture=$(mktemp -d)
trap 'rm -rf -- "$fixture"' EXIT
source_root="$fixture/source"
mkdir -p "$source_root/target" "$source_root/app/assets" "$source_root/scripts" "$source_root/packaging" "$fixture/bin"
mkdir -p "$source_root/target/libexec/window-side" "$source_root/third_party/looking-glass"
cp "$root/third_party/looking-glass/LICENSE" "$root/third_party/looking-glass/README.window-side.md" "$source_root/third_party/looking-glass/"
printf '#!/usr/bin/env bash\nexit 0\n' > "$source_root/target/libexec/window-side/window-side-viewer"
chmod +x "$source_root/target/libexec/window-side/window-side-viewer"
cp "$root/install.sh" "$root/LICENSE" "$root/README.md" "$source_root/"
cp "$root/scripts/package-release.sh" "$root/scripts/system-deps.sh" "$source_root/scripts/"
cp "$root/packaging/window-side.desktop" "$root/packaging/window-side-viewer.desktop" "$source_root/packaging/"
cp -R "$root/icons" "$source_root/"
cp -R "$root/docs" "$source_root/"
cp -R "$root/app/assets/fonts" "$source_root/app/assets/"
printf '#!/usr/bin/env bash\nprintf "ws 0.1.0\\n"\n' > "$source_root/target/ws"
chmod +x "$source_root/target/ws"
git -C "$source_root" init -q
git -C "$source_root" add .
git -C "$source_root" -c user.name=Fixture -c user.email=fixture@example.invalid commit -qm 'Packaging fixture'
bash "$source_root/scripts/package-release.sh" --output "$fixture/release"
tar -xzf "$fixture/release/window-side-0.1.0-linux-x86_64.tar.gz" -C "$fixture"
diff -qr "$root/icons/hicolor" "$fixture/window-side-0.1.0-linux-x86_64/icons/hicolor"
diff -qr "$root/docs" "$fixture/window-side-0.1.0-linux-x86_64/docs"
cmp "$source_root/target/libexec/window-side/window-side-viewer" "$fixture/window-side-0.1.0-linux-x86_64/libexec/window-side/window-side-viewer"
diff -qr "$source_root/third_party" "$fixture/window-side-0.1.0-linux-x86_64/third_party"
# Run just the package function, without building or installing system packages.
cat > "$fixture/bin/gtk-update-icon-cache" <<'CACHE'
#!/usr/bin/env bash
printf '%s\n' "$*" > "$WS_ICON_CACHE_LOG"
exit 1
CACHE
chmod +x "$fixture/bin/gtk-update-icon-cache"
export PATH="$fixture/bin:$PATH" WS_ICON_CACHE_LOG="$fixture/cache.log"
(
  source "$root/packaging/PKGBUILD.in"
  pkgdir="$fixture/package"
  mkdir -p "$fixture/aur"
  ln -s "$source_root" "$fixture/aur/window-side-$pkgver"
  cd "$fixture/aur"
  package
)
diff -qr "$root/app/assets/fonts" "$fixture/window-side-0.1.0-linux-x86_64/app/assets/fonts"
diff -qr "$root/app/assets/fonts" "$fixture/package/usr/share/window-side/fonts"
diff -qr "$root/icons/hicolor" "$fixture/package/usr/share/icons/hicolor"
cmp "$source_root/target/libexec/window-side/window-side-viewer" "$fixture/package/usr/libexec/window-side/window-side-viewer"
grep -Fxq -- "-f -t $fixture/package/usr/share/icons/hicolor" "$fixture/cache.log"
echo 'Icon packaging fixtures passed: release tree, package tree and optional cache failure'
