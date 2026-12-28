# Development and release

window-side is one [Blood](https://github.com/anomalyco/blood) program, `ws`. The package is in `app/`: `app/gui/` draws the window, and every other command prints JSON. The interface library is vendored in `third_party/blood-ui`.

## Building

```sh
bash scripts/system-deps.sh --build  # prints the exact distro install command
./ops build                          # writes target/ws
./ops check
```

`workspace.blood` pins the Blood version. `scripts/blood.sh` says how to install Blood when it is missing, and stops with the package command when a library is missing. The first build downloads a static wgpu-native, checked against a pinned hash.

Blood cannot read files while building, so guest scripts, skills, the Omarchy panel and tray icons are bundled into `app/`. Run `./ops assets` after editing their sources; `./ops check` rejects stale copies.

The window draws with Vulkan, so it needs a Vulkan driver. Programs run on processors with x86-64-v3 (2013 or later) and need the glibc they were linked against or a newer one. That is why CI builds the released `ws` on Ubuntu 24.04.

## Looking Glass viewer

The customized source and its bundled dependencies live in `third_party/looking-glass`; regular clones need no submodules or source download. Install its C/C++ build dependencies using the pinned [upstream build guide](../third_party/looking-glass/doc/build.rst). This version also needs FUSE 3 development headers (`fuse3` on Arch, `libfuse3-dev` on Debian/Ubuntu, `fuse3-devel` on Fedora).

`./ops dev` and `release:build` build the viewer into `target/libexec/window-side/window-side-viewer`. The installer puts it under `PREFIX/libexec/window-side/`. The app finds it from its own installation prefix and never falls back to `looking-glass-client` on PATH. Launch errors include the service exit code and stderr. Reopen the app after installing an update. Client builds disable native CPU tuning, so a release is not tied to the build machine's processor.

Release archives include the viewer and its complete vendored source with licenses. Other distro builds and physical Windows input need their own verification.

## Checks

- `./ops check` runs types, lint, unit tests, the build, and fixtures for the CLI, root side, installer and packaging. libvirt, the guest agent and package managers are fakes.
- `./ops gui:smoke`, `gui:tray` and `gui:perf` open the real window in an invisible OmaBox. They use synthetic data through `WS_GUI_FIXTURE`: `setup`, `status`, `stopped`, `first-boot-start`, `first-boot-ready` or `unavailable`. Nothing reaches the VM, setup or the keyring.
- `./ops guest:check` needs an already running guest. It reads script syntax, VM guards and driver readiness without applying anything.

`./ops dev` builds and opens the app; agents must run it inside OmaBox.

`./ops icons` regenerates every icon size from `icons/source/window-side.svg` with the dev-only `rsvg-convert` and `magick`.

## CI and releases

CI runs only on manual dispatch and `v*` tags; branch pushes and pull requests do not start it. Run `./ops check` locally before pushing. After pushing to `main`, `./ops ci:run` dispatches and watches it. It needs authenticated `gh` and `jq`.

Tag runs verify the tag against the binary version and create a **draft prerelease** with the archive and checksum. The version is in `app/version.blood`. Release promotion and AUR publication remain manual. Packaging refuses dirty source unless `--allow-dirty` marks a local preview. See `plan/github-release/summary.md` and `plan/v1/` for decisions and remaining runtime work.

The public bootstrap is `get.sh`; advance its version only when the new release is ready. `tests/bootstrap.sh` covers verification, failure propagation and forwarded installer options.
