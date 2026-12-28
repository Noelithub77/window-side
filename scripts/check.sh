#!/usr/bin/env bash
# Every host-safe check. Independent ones run side by side; only a failure prints its output.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
cd "$root"
logs=$(mktemp -d)
trap 'rm -rf -- "$logs"' EXIT
together() {
  local names=() jobs=() failed=0 i
  for command in "$@"; do
    local name=${command//[^a-zA-Z0-9]/-}
    $command > "$logs/$name" 2>&1 & jobs+=($!); names+=("$name|$command")
  done
  for i in "${!jobs[@]}"; do
    if wait "${jobs[$i]}"; then echo "ok      ${names[$i]#*|}"
    else failed=1; echo "failed  ${names[$i]#*|}"; cat "$logs/${names[$i]%%|*}"; fi
  done
  return "$failed"
}
bash scripts/blood.sh check > "$logs/check" 2>&1 || { cat "$logs/check"; exit 1; }
echo 'ok      scripts/blood.sh check'
together 'bash scripts/blood.sh test' 'bash scripts/blood.sh build' 'node scripts/assets.mjs --check' 'bash scripts/icons.sh check' 'python3 tests/ntfs-mount.py'
together 'bash tests/first-boot.sh' 'bash tests/packages.sh' 'bash tests/root-setup.sh' 'bash tests/lend.sh' 'bash tests/icon-packaging.sh' 'bash tests/bootstrap.sh' 'bash tests/install.sh' 'bash scripts/looking-glass.sh test'
