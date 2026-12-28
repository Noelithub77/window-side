#!/usr/bin/env bash
# How fast the window opens, and what it costs while nothing happens. The box draws without a graphics card, so compare builds, not machines.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
[[ $# == 2 && "$1" == --output && "$2" == /* && ! -e "$2" ]] || { echo 'Usage: ./ops gui:perf --output /absolute/new-directory' >&2; exit 2; }
output=$2
binary="${WS_GUI_BINARY:-$root/target/ws}"
[[ -x "$binary" ]] || { echo 'Run ./ops build first' >&2; exit 1; }
mkdir -m 700 -p "$output"
box="window-side-perf-$$"
trap 'code=$?; trap - EXIT; omabox down "$box" >&2 || code=1; exit "$code"' EXIT
omabox up "$box" --no-shell --net isolated --size 1280x900@60 --seed "$binary:.local/bin/ws" --seed "$root/app/assets/fonts:.local/share/window-side/fonts" --json > "$output/box.json"
for screen in status stopped setup first-boot-start; do
  start=$(date +%s%3N)
  omabox run -b "$box" -d -- env WS_GUI_FIXTURE="$screen" sh -c 'exec "$HOME/.local/bin/ws"' >/dev/null
  omabox wait -b "$box" --timeout 20s window class:window-side >/dev/null
  opened=$(( $(date +%s%3N) - start ))
  sleep 2
  # Processor ticks over five quiet seconds, then private memory.
  omabox run -b "$box" -- sh -c 'pid=$(pgrep -x ws); ticks() { cut -d" " -f14,15 /proc/$pid/stat | tr " " "+"; }; a=$(ticks); sleep 5; b=$(ticks)
    echo "$(( (b) - (a) )) $(getconf CLK_TCK) $(awk "/^Private/{sum+=\$2} END{print sum}" /proc/$pid/smaps_rollup)"; kill $pid' > "$output/$screen.txt"
  read -r ticks rate private < "$output/$screen.txt"
  jq -n --arg screen "$screen" --argjson opened "$opened" --argjson ticks "$ticks" --argjson rate "$rate" --argjson private "$private" \
    '{screen:$screen, openedMs:$opened, idleCpuPercent:($ticks / $rate / 5 * 1000 | round / 10), privateMiB:($private / 1024 | round)}'
  omabox wait -b "$box" --timeout 10s window class:window-side --gone >/dev/null
done | jq -s '{environment:"isolated-omabox", screens:.}' | tee "$output/perf.json"
