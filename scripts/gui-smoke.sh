#!/usr/bin/env bash
# Opens every screen in one fresh, isolated OmaBox on synthetic data and photographs it.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
usage() { echo 'Usage: ./ops gui:smoke [--binary /absolute/ws] --output /absolute/new-directory' >&2; exit 2; }
binary="$root/target/ws"; output=''
while (( $# )); do
  (( $# >= 2 )) || usage
  case "$1" in --binary) binary=$2 ;; --output) output=$2 ;; *) usage ;; esac
  shift 2
done
[[ "$output" == /* && ! -e "$output" && "$binary" == /* ]] || usage
[[ -x "$binary" ]] || { echo 'Run ./ops build first' >&2; exit 1; }
mkdir -m 700 -p "$output"
box="window-side-smoke-$$"
cleanup() {
  code=$?
  trap - EXIT
  omabox log -b "$box" run -n 100 > "$output/run.log" 2>&1 || true
  omabox down "$box" >&2 || code=1
  jq -n --argjson success "$([[ "$code" == 0 ]] && echo true || echo false)" --arg output "$output" '{environment:"isolated-omabox", success:$success, artifacts:$output, hostSetupApplied:false, guestActionsRun:false}' | tee "$output/result.json"
  exit "$code"
}
trap cleanup EXIT
omabox up "$box" --no-shell --net isolated --size 1280x900@60 --seed "$binary:.local/bin/ws" --seed "$root/app/assets/fonts:.local/share/window-side/fonts" --json > "$output/box.json"
for screen in setup first-boot-start first-boot-ready status stopped monitor unavailable; do
  omabox run -b "$box" -d -- env WS_GUI_FIXTURE="$screen" sh -c 'exec "$HOME/.local/bin/ws"' >/dev/null
  omabox wait -b "$box" --timeout 20s window class:window-side >/dev/null
  sleep 1
  omabox shot -b "$box" --window class:window-side -o "$output/$screen.png" >/dev/null
  # Still running, so nothing failed while drawing.
  omabox run -b "$box" -- pgrep -x ws >/dev/null || { echo "The $screen screen closed by itself" >&2; exit 1; }
  omabox run -b "$box" -- pkill -x ws
  omabox wait -b "$box" --timeout 10s window class:window-side --gone >/dev/null
done
