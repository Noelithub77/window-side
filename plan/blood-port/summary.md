# Port to Blood

window-side is moving from Rust, Tauri and React to one Blood binary. The Rust app stays until the Blood one passes the same checks. Then it is deleted. Do not build the Rust app for this work.

## Decisions

- **Window:** pure Blood `ui`, no web engine. [chosen]
- **Look:** see-through glass over the compositor's blur, light type, no panels or boxes. [chosen]
- **Main screen, "Melt":** the picture of Windows fades into the glass. Below it sit the title, the actions, four readings and one curve for the picked reading. [chosen]
- **Windows off:** the last session's picture, out of focus, with the title and Launch. No "last open" line. The picture is saved only for this screen. [chosen]
- **Power, "Full pause":** the picture blurs behind three large words. Arrows or Tab move, Enter or Space chooses, Escape closes, P opens. Force stop needs two presses in a row. [chosen]
- **Settings, welcome, setup, first boot:** keep the original look: icon tiles, pastel colours, cards. Only the main screen and the full pause are new designs. [chosen]
- **Graphics card owner:** a Linux/Windows switch in the settings Windows card, since the main screen has no place for it. It asks once more before restarting.

## Layout

- `app/`: the Blood package `ws`. `app/gui/` holds the window.
- `third_party/blood-ui/`: vendored `ui`; see its `README.window-side.md`.
- `scripts/blood-setup.sh`: fetches wgpu-native. Run it once before building.
- `scripts/icons.mjs`: turns Lucide icons into stroke tables.
- `scripts/assets.mjs`: bundles the Windows scripts.

## Open

- Capturing the picture: libvirt for the normal display, the vendored Looking Glass viewer for the other. Neither is tried yet.
- Installer, packages, `./ops`, CI and docs still build the Rust app. They switch next; Rust, Tauri and React go last.
- Never tried against the real Windows: `secret-tool` sign-in, opening Looking Glass, and setup from the live window.

## Ported

- Every `ws` command, detection, setup planning, the root side, first boot, the tray and the single instance.
- All screens: main, full pause, settings, welcome, setup and first boot. Setup applies exactly the plan that was reviewed.
- Config reading, `virsh`, guest agent, metrics, GPU checks, start, stop, force stop, monitors, desktop windows, SPICE console, Looking Glass opening.
- CLI: `status`, `define`, `launch`, `console`, `stop`, `force-stop`.
- Settings: sign-in password, resolution, Looking Glass setup, appearance. A launch signs in to Windows afterwards.
- The password goes through `secret-tool` (libsecret) under the same attributes as the Rust app, so a saved one carries over. Packaging must add it: `libsecret` on Arch and Fedora, `libsecret-tools` on Debian and Ubuntu.
- Omarchy 4 moved its theme to `~/.local/state/omarchy/current` and names its colours. Both layouts are read. The Rust app reads only the old one, so its Omarchy look is missing there.
- KDE and GNOME are reached through `busctl`, so no D-Bus library is needed. Only parsing is tested there.

## How it runs

- `app/live.blood` has two background tasks: one watches Windows every two seconds, one runs button actions. The window only copies finished results, so it never waits for libvirt.
- `WS_GUI_FIXTURE=status` (or `stopped`, `unavailable`, ...) shows synthetic data and reaches nothing on the host. Without it the window is live.
- `node scripts/assets.mjs` bundles the Windows scripts into `app/assets.blood`. Run it after editing them.
