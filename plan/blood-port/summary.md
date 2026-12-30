# Port to Blood

window-side is one Blood binary. It replaced a Rust, Tauri and React app in December 2026; that code is in Git history before the commit that removed it.

## Decisions

- **Window:** pure Blood `ui`, no web engine. [chosen]
- **Look:** see-through glass over the compositor's blur, light type. [chosen]
- **Main screen, Windows fills it:** the picture of Windows fills the window, clear while it runs and faded while it is off. One bar at the bottom holds how Windows is, then readings (running) or what it gets (otherwise), then what can be done. Pressing a reading shows its graph above the bar. In a narrow window the bar has two rows; a long message gets a row of its own. It replaced the dimmed picture with one large centred word. [chosen]
- **Viewer keys:** behind a keyboard button beside settings, while Looking Glass shows Windows. The first time Windows opens, a notification says that Ctrl + Alt frees the mouse. [chosen]
- **Stopping, in place:** Open, Shut down and Force stop sit on the page. Force stop asks there, with Force stop and Continue; Escape continues. It is offered during a start and a shutdown too. It replaced the full pause and its large words. [chosen]
- **Left out of the main screen:** upload speed and the number of Windows processes, which the Rust app showed. [chosen]
- **Settings, welcome, setup, first boot:** keep the original look: icon tiles, pastel colours, cards. Only the main screen is a new design. [chosen]
- **Graphics card owner:** a Linux/Windows switch on the landing only, not in settings. It asks once more before restarting. [chosen]
- **Lending the card:** in a normal boot Windows can borrow the whole card while it runs (`gpu.lend`, off by default). A monitor on the card or a program using it always wins, and Windows then uses the virtual display. The switch is in settings; the bar on the main screen says why the card stays with Linux. [chosen]

## Layout

- `app/`: the Blood package `ws`. `app/gui/` holds the window.
- `third_party/blood-ui/`: vendored `ui`; see its `README.window-side.md`.
- `scripts/blood-setup.sh`: fetches wgpu-native. Run it once before building.
- `scripts/icons.mjs`: turns Lucide icons into stroke tables.
- `scripts/assets.mjs`: bundles the Windows scripts.

## Open

- Starting, signing in, opening Looking Glass, shutting down, taking its picture and moving 2 GB of memory out and back work on the real Windows. Never tried there: the app balancing memory by itself, and setup from the live window.
- Lending has never moved a real card: only a sandbox with a pretend one (`tests/lend.sh`). Taking a healthy card from the NVIDIA driver and getting it back are unproven.
- Screen readers: the window describes its controls, but the build leaves out the D-Bus bridge that would announce them.

## Ported

- Every `ws` command, detection, setup planning, the root side, first boot, the tray and the single instance.
- All screens: main, settings, welcome, setup and first boot. Setup applies exactly the plan that was reviewed.
- Config reading, `virsh`, guest agent, metrics, GPU checks, start, stop, force stop, monitors, desktop windows, SPICE console, Looking Glass opening.
- CLI: `status`, `define`, `launch`, `console`, `stop`, `force-stop`.
- Settings: sign-in password, resolution, Looking Glass setup, appearance. A launch signs in to Windows afterwards.
- The password goes through `secret-tool` (libsecret) under the same attributes as the Rust app, so a saved one carries over. Packaging must add it: `libsecret` on Arch and Fedora, `libsecret-tools` on Debian and Ubuntu.
- Omarchy 4 moved its theme to `~/.local/state/omarchy/current` and names its colours. Both layouts are read. The Rust app reads only the old one, so its Omarchy look is missing there.
- KDE and GNOME are reached through `busctl`, so no D-Bus library is needed. Only parsing is tested there.

## How it runs

- `app/vm/memory.blood` decides how much memory Windows gets: at the start what fits (4 GB up to the setting, leaving Linux 2 GB; a headless `ws start` takes 4 GB at most), then less when Linux has under 2 GB left and more when it has plenty. It only moves on a fresh reading, so never below what Windows uses. With the graphics card passed through it cannot move.
- `app/vm/lend.blood` lends the card. `ws` looks first and names what is in the way; the root hook `window-side-graphics` looks again right before libvirt takes the card, because an NVIDIA driver in use would wait forever and only root sees every program. It also pauses NVIDIA's own services. libvirt gives the card back on every kind of stop. Any refusal or failure ends in a normal start; only a card that hangs for 90 seconds stops it.
- While it is lent, `boot_profile` says GPU, so memory, readings and the viewer behave as in the GPU boot entry. All memory is pinned, so the start limits Windows to what fits.
- Listing graphics cards already opens the NVIDIA one, so with lending on the app hides that driver from itself. Hyprland must not hold the card either, which turns off sockets wired to it for that login.
- Force stop has its own task, so it works while a start or shutdown is waiting.
- Black and nearly empty screens are never kept as the last picture.
- The viewer opens right after power-on (`show_boot`). It shows the VM's plain screen over SPICE and changes to Looking Glass by itself once Windows' display is up (`finish_boot`). The console stands in where Looking Glass did not work last time. Checked with a firmware-only VM; the change-over during a real Windows start has not been seen yet.
- A start says how far it is and can be cancelled, which asks Windows to shut down cleanly. One lock lets the app, tray and panel open Windows one at a time.
- Each reading starts one PowerShell inside Windows. The app and the panel share it (`shared_reading`), and take it at most every ten seconds while another window is in use.
- Nobody asks for readings while Windows starts: every start holds `start.lock` until Windows is shown, and `ws metrics` then says `"starting":true`.
- Who is signed in comes from the guest agent's own `guest-get-users`; PowerShell is only the fallback for an old agent.
- The picture of Windows is taken every six seconds while the window is open: the newest frame in Looking Glass's shared memory (`app/display/frame.blood`), or a libvirt screenshot. Updating the viewer may move that memory layout, so its version numbers are checked.
- `app/live.blood` has two background tasks: one watches Windows every two seconds, one runs button actions. The window only copies finished results, so it never waits for libvirt.
- `WS_GUI_FIXTURE=status` (or `stopped`, `unavailable`, ...) shows synthetic data and reaches nothing on the host. Without it the window is live.
- `./ops assets` bundles the Windows scripts into `app/assets.blood`. Run it after editing them.
