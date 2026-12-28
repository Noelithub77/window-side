# Vendored Blood `ui`

This is `pkg/ui` and its nested packages from Blood v0.0.25 (commit `427981f`), without its tests and its macOS, iOS and Windows builds.

It is vendored for three changes:

- **One file to install.** `package.blood` links a static wgpu-native from `wgpu/lib`. `scripts/blood-setup.sh` downloads it and checks its hash. Upstream expects wgpu-native in `/usr/local`.
- **See-through windows.** `linux/shell_linux.c` turns on transparency for every Wayland window. Upstream does this only for panels.
- **Sharp text at fractional scales.** Upstream asks only for whole scales, so at 125% the desktop shrinks a double-size picture and blurs it. `linux/wayland_linux.c` and `linux/shell_linux.c` use `wp_fractional_scale_v1` with a viewport instead. Their protocol files in `linux/third_party` come from `wayland-scanner`.

To update, copy the new release over this folder and reapply all three changes. Keep the version equal to `toolchain` in `workspace.blood`.
