# Port to Blood

window-side is moving from Rust, Tauri and React to one Blood binary. The Rust app stays until the Blood one passes the same checks. Then it is deleted. Do not build the Rust app for this work.

## Decisions

- **Window:** pure Blood `ui`, no web engine. [chosen]
- **Look:** see-through glass over the compositor's blur, light type, no panels or boxes. [chosen]
- **Main screen, "Melt":** the picture of Windows fades into the glass. Below it sit the title, the actions, four readings and one curve for the picked reading. [chosen]
- **Windows off:** the last session's picture, out of focus, with the title and Launch. No "last open" line. The picture is saved only for this screen. [chosen]

## Layout

- `app/`: the Blood package `ws`. `app/gui/` holds the window.
- `third_party/blood-ui/`: vendored `ui`; see its `README.window-side.md`.
- `scripts/blood-setup.sh`: fetches wgpu-native. Run it once before building.
- `scripts/icons.mjs`: turns Lucide icons into stroke tables.

## Open

- Power menu, settings, setup, first boot and welcome screens.
- Capturing the picture: libvirt for the normal display, the vendored Looking Glass viewer for the other. Neither is tried yet.
- Everything behind the window: config, detection, setup, VM, guest, display, tray and the CLI. The window runs on fixture data until then.
