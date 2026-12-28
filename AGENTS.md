# window-side agent instructions

## Purpose

window-side runs the Windows install from a dual boot as a KVM virtual machine
on Linux, or boots it natively. `ws` is one Blood binary: bare `ws` opens the
app (welcome, guided setup, live overview, settings, tray); every other
command is a JSON-printing CLI for people and agents.

It is a general Linux app, not an Omarchy app. Primary targets:

- Distros: Arch, Ubuntu/Debian and Fedora families (from `/etc/os-release`).
- Desktops: Hyprland, KDE Plasma and GNOME.
- Boot loaders: Limine, GRUB and systemd-boot.
- The Omarchy panel is an optional add-on, offered only on Omarchy.

For the window and how it runs, read `plan/blood-port/summary.md` first.
Host and VM platform decisions live in `plan/v2-app/summary.md`.

## Layout

```text
app/                     the Blood package `ws`
  main.blood             entry; bare `ws` opens the window
  live.blood             background tasks: watching Windows, running actions
  cli/                   commands and their help
  config.blood           config.json, its schema, `ws config`
  detect/                Windows installs, GPUs, CPUs, distro family
  setup/                 plan and apply: domain XML, allowlisted root files, pkexec side, first boot
  vm/                    libvirt lifecycle, virsh, guest drivers, boot profile
  guest/                 guest agent, metrics, updates, sign-in keyring, SSH
  display/               desktop layer (Hyprland, KDE, GNOME), console, Looking Glass, desktop picture
  gui/                   screens and widgets
  tray/                  D-Bus tray icon and single instance
  fixture.blood          synthetic data for `WS_GUI_FIXTURE`
  assets/fonts/          fonts, installed beside the app
workspace.blood          pinned Blood version
skills/                  agent skills (SKILL.md), bundled into `ws`
site/                    Landing page (Vite, GSAP, rough.js, WebGL), deployed with cf
assets/                  guest PowerShell, Omarchy plugin, agent prompt
third_party/looking-glass/ vendored B7-829 client and its bundled dependencies
third_party/blood-ui/     vendored Blood `ui`; see its README.window-side.md
scripts/, tests/         GUI, installer, first-boot and guest checks
packaging/, install.sh   desktop entry, AUR template, one-command installer
plan/                    design notes (`blood-port` is current, `landing` for the site)
```

## Commands

Use `./ops --help` first; prefer it over one-off scripts.

- `./ops check`: types, lint, unit tests, build, CLI, first-boot, root-side and installer fixtures, about 20 seconds. Run after every change.
- `./ops build`: writes `target/ws`. `scripts/blood.sh` runs the pinned Blood; `blood test` alone is the fast inner loop.
- `./ops assets`: bundles guest scripts, skills, the panel and tray icons into `app/`. Run after editing them.
- `./ops ci:run`: dispatch CI on GitHub `main` and watch it; authenticated `gh` and `jq` required.
- `./ops gui:smoke --output /new/abs/dir`: opens and photographs every screen in OmaBox; `--binary FILE` checks an installed one.
- `./ops guest:check`: read-only checks in a running Windows guest. Never start the VM just for a check without asking.
- `./ops looking-glass:build|test|install|status`: vendored viewer; read
  `third_party/looking-glass/README.window-side.md` before client edits or upstream
  updates. The app installer owns its private viewer; no system client is used.
- `./ops dev`: build and replace this checkout's development app.
- `./ops deploy:local`: build, install into `~/.local`, and on Omarchy link the panel to `assets/plugin` (`plugin:link` alone relinks and reloads it).
- `./ops plugin:test`: Omarchy panel regression in OmaBox with a mocked `ws`.
- `./ops gui:perf --output /new/abs/dir`: opening time, idle processor use and memory in OmaBox. The host's load moves the numbers, so compare builds in alternating runs.
- `./ops gui:tray --output /new/abs/dir`: tray, close and reopen, single instance.
- `./ops site:check`: landing page lint and build. `site:dev` serves it; `site:deploy [--dry-run]` builds and deploys it to window-side.allpyq.in with the `cf` CLI.

CI is manual and `v*` tag-only to save minutes. Run `./ops check` locally before
pushing; branch pushes and pull requests do not trigger CI. The released `ws` is
built on Ubuntu 24.04, because a program needs the glibc it was linked against or newer.

## Rules

- No escapes: handle or pass on every failure; no `panic` in runtime paths. Fail with a `Problem` and a clear message.
- Keep files under about 500 lines, comments short, and sentence case everywhere (never full caps).
- Ask before new dependencies, architecture changes or new public behaviour. Prefer Blood's own packages.
- Background tasks touch the host; the window only takes their finished results and never waits.
- Package lists live once, in `app/detect/distro.blood`. The root side installs only packages known for the plan's distro family and writes only the paths in `app/setup/files.blood` `ALLOWED`.
- Config changes go through `Config::save` (validated, atomic, with the schema beside it). Agents edit config with `ws config set`, never by hand.
- Use the desktop layer (`app/display/desktop.blood`) instead of calling `hyprctl` or a desktop's tools directly.

## UI

- Calm, minimal, pastel and rounded (Luma-like). Show state with chips, dots and icons, not sentences.
- One entry point per action; secondary actions go in menus. Destructive actions need a second click.
- The main screen has its own design, one page for every state (`app/gui/landing.blood`); every other screen keeps icon tiles, pastel colours and cards.
- Colours blend in linear light: 8% white in CSS is about `white(0.022)` here.
- Every pressable thing goes through `press` or `hit_face`, which give it a keyboard focus ring.
- The site uses oxlint, never ESLint. Add no formatters or formatter configs.

## Verification

- GUI checks run only in an isolated OmaBox. Never launch, drive or capture the live desktop.
- Fixture tests must keep off the real session bus (`tests/first-boot.sh` points `DBUS_SESSION_BUS_ADDRESS` at a missing socket).
- Ubuntu, Fedora, KDE, GNOME, GRUB and systemd-boot paths are unit-tested only unless stated otherwise. Report what each check proved and what stays unverified.

## Git

- Work on `main`. Commit and push each finished step, staging only the task's files.
- Commit messages: a clear title, then a short Markdown body explaining what changed and why.
- Machine config lives in dotfiles (`~/dotfiles/linux/window-side`, stowed to `~/.config/window-side`); this repo holds only source.
