# Port to Blood

window-side is moving from Rust, Tauri and React to one Blood binary. The Rust app stays until the Blood one passes the same checks. Then it is deleted. Do not build the Rust app for this work.

## Decisions

- **Window:** pure Blood `ui`, no web engine. [chosen]
- **Look:** see-through glass over the compositor's blur, light type, no panels or boxes. [chosen]
- **Main screen, "Melt":** the picture of Windows fades into the glass. Below it sit the title, the actions, four readings and one curve for the picked reading. [chosen]
- **Windows off:** the last session's picture, out of focus, with the title and Launch. No "last open" line. The picture is saved only for this screen. [chosen]
- **Power, "Full pause":** the picture blurs behind three large words. Arrows or Tab move, Enter or Space chooses, Escape closes, P opens. Force stop needs two presses in a row. [chosen]

## Layout

- `app/`: the Blood package `ws`. `app/gui/` holds the window.
- `third_party/blood-ui/`: vendored `ui`; see its `README.window-side.md`.
- `scripts/blood-setup.sh`: fetches wgpu-native. Run it once before building.
- `scripts/icons.mjs`: turns Lucide icons into stroke tables.
- `scripts/assets.mjs`: bundles the Windows scripts.

## Open

- Settings, setup, first boot and welcome screens.
- Capturing the picture: libvirt for the normal display, the vendored Looking Glass viewer for the other. Neither is tried yet.
- The window: tray, single instance, and the saved picture. Closing the window during a launch still finishes the launch.
- Behind it: detection, setup, first boot, restart into the other boot entry, sign-in after a launch, SSH, copy, exec, updates, resolution, drivers, skills, agents, and most CLI commands.

## Ported

- Config reading, `virsh`, guest agent, metrics, GPU checks, start, stop, force stop, monitors, desktop windows, SPICE console, Looking Glass opening.
- CLI: `status`, `define`, `launch`, `console`, `stop`, `force-stop`.
- `launch` does not sign in to Windows yet.
- KDE and GNOME are reached through `busctl`, so no D-Bus library is needed. Only parsing is tested there.

## How it runs

- `app/live.blood` has two background tasks: one watches Windows every two seconds, one runs button actions. The window only copies finished results, so it never waits for libvirt.
- `WS_GUI_FIXTURE=status` (or `stopped`, `unavailable`, ...) shows synthetic data and reaches nothing on the host. Without it the window is live.
- `node scripts/assets.mjs` bundles the Windows scripts into `app/assets.blood`. Run it after editing them.
