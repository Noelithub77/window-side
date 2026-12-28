# Port to Blood

window-side is one Blood binary. It replaced a Rust, Tauri and React app in December 2026; that code is in Git history before the commit that removed it.

## Decisions

- **Window:** pure Blood `ui`, no web engine. [chosen]
- **Look:** see-through glass over the compositor's blur, light type, no panels or boxes. [chosen]
- **Main screen, "Melt":** the picture of Windows fades into the glass. Below it sit the title, the actions, four readings and one curve for the picked reading. [chosen]
- **Windows off, "Landing":** the last session's picture fills the window, dimmed, behind a centred column: the mark, a state chip, memory, threads and storage, Launch, and the graphics card switch. The same screen shows a start (Cancel) and low memory (Not now, Launch anyway). It gives way to Melt once Windows is up. [chosen]
- **Power, "Full pause":** the picture blurs behind three large words. Arrows or Tab move, Enter or Space chooses, Escape closes, P opens. Force stop needs two presses in a row. [chosen]
- **Settings, welcome, setup, first boot:** keep the original look: icon tiles, pastel colours, cards. Only the main screen and the full pause are new designs. [chosen]
- **Graphics card owner:** a Linux/Windows switch on the landing only, not in settings. It asks once more before restarting. [chosen]

## Layout

- `app/`: the Blood package `ws`. `app/gui/` holds the window.
- `third_party/blood-ui/`: vendored `ui`; see its `README.window-side.md`.
- `scripts/blood-setup.sh`: fetches wgpu-native. Run it once before building.
- `scripts/icons.mjs`: turns Lucide icons into stroke tables.
- `scripts/assets.mjs`: bundles the Windows scripts.

## Open

- Starting, signing in, opening Looking Glass, shutting down, taking its picture and moving 2 GB of memory out and back work on the real Windows. Never tried there: the app balancing memory by itself, and setup from the live window.
- Screen readers: the window describes its controls, but the build leaves out the D-Bus bridge that would announce them.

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

- `app/vm/memory.blood` decides how much memory Windows gets: at the start what fits (4 GB up to the setting, leaving Linux 2 GB), then less when Linux has under 2 GB left and more when it has plenty. It only moves on a fresh reading, so never below what Windows uses. With the graphics card passed through it cannot move.
- Force stop has its own task, so it works while a start or shutdown is waiting.
- Black and nearly empty screens are never kept as the last picture.
- A start says how far it is and can be cancelled, which asks Windows to shut down cleanly. One lock lets the app, tray and panel open Windows one at a time.
- Each reading starts PowerShell inside Windows, so none are taken while Windows starts or stops, and only every ten seconds while another window is in use.
- The picture of Windows is taken every six seconds while the window is open: the newest frame in Looking Glass's shared memory (`app/display/frame.blood`), or a libvirt screenshot. Updating the viewer may move that memory layout, so its version numbers are checked.
- `app/live.blood` has two background tasks: one watches Windows every two seconds, one runs button actions. The window only copies finished results, so it never waits for libvirt.
- `WS_GUI_FIXTURE=status` (or `stopped`, `unavailable`, ...) shows synthetic data and reaches nothing on the host. Without it the window is live.
- `./ops assets` bundles the Windows scripts into `app/assets.blood`. Run it after editing them.
