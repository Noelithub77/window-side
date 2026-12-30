#!/usr/bin/env bash
# Lends a pretend graphics card in a sandbox: the real `ws` and the real root hook, with fake sysfs, libvirt and services.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
binary=$(realpath "${WS_TEST_BINARY:-$root/target/ws}")
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
mkdir -p "$work/bin"
sed "s/@DOMAIN@/fixture/" "$root/assets/host/graphics-hook.sh" > "$work/hook"; chmod +x "$work/hook"
# As libvirt prints it; the second address is the card's place inside Windows.
cat > "$work/xml" <<'XML'
<domain type='kvm'>
  <devices>
    <hostdev mode='subsystem' type='pci' managed='yes'>
      <driver name='vfio'/>
      <source>
        <address domain='0x0000' bus='0x01' slot='0x00' function='0x0'/>
      </source>
      <address type='pci' domain='0x0000' bus='0x05' slot='0x00' function='0x0'/>
    </hostdev>
  </devices>
</domain>
XML
# Enough to lend the card, however full this computer is.
printf 'MemTotal: 33554432 kB\nMemAvailable: 16777216 kB\n' > "$work/meminfo"
stand_in() { printf '#!/usr/bin/bash\n%s\n' "$2" > "$work/bin/$1"; chmod +x "$work/bin/$1"; }
for name in omarchy notify-send udisksctl sudo; do stand_in "$name" 'exit 0'; done
stand_in env 'echo "$*" >> /world/env'
stand_in findmnt 'exit 1'
stand_in lsblk '[[ $* == *UUID* ]] && echo fixture-uuid || echo /dev/fixture'
stand_in journalctl 'cat /world/kernel 2>/dev/null || true'
stand_in systemctl 'echo "$*" >> /world/services; [[ $1 != is-active ]] || [[ $3 == nvidia-powerd.service ]]'
# Like libvirt: the hook decides first, then the card moves, and it comes back however the start ends.
stand_in virsh 'shift 2; w=/world; echo "$*" >> $w/virsh; device=/sys/bus/pci/devices/0000:01:00.0
move() { ln -sfn "/sys/bus/pci/drivers/$1" $device/driver; }
case $1 in
  domstate) cat $w/state ;;
  net-info) printf "Active: yes\nAutostart: yes\n" ;;
  define) : > $w/devices ;;
  attach-device) cat "$3" >> $w/devices ;;
  start)
    [[ ! -e $w/before-start ]] || . $w/before-start
    if ! said=$(/hook "$2" prepare begin - < $w/devices 2>&1); then
      /hook "$2" release end - < /dev/null; echo "error: Hook script execution failed: internal error: Child process unexpected exit status 1: $said" >&2; exit 1
    fi
    if [[ -s $w/devices ]]; then
      if [[ -e $w/machine-fails ]]; then /hook "$2" release end - < /dev/null; echo "error: vfio 0000:01:00.0: group is not viable" >&2; exit 1; fi
      move vfio-pci
    fi
    echo running > $w/state ;;
  shutdown) [[ ! -s $w/devices ]] || move nvidia; /hook "$2" release end - < /dev/null; echo "shut off" > $w/state ;;
  qemu-agent-command) [[ $3 == *guest-get-users* ]] && echo "{\"return\":[{\"user\":\"tester\"}]}" || echo "{\"return\":{}}" ;;
esac'

card=sys/bus/pci/devices/0000:01:00.0
# lend_case NAME PREPARE CHECK : each runs in a new world with a free card.
lend_case() {
  local w="$work/$1"
  mkdir -p "$w"/{world,home/.config/window-side} "$w/$card"/{drm/card0/card0-HDMI-A-2,drm/renderD129,iommu_group/devices/0000:01:00.0} "$w"/sys/bus/pci/drivers/{nvidia,vfio-pci} "$w/driver/nvidia/gpus/0000:01:00.0"
  echo 0x10de > "$w/$card/vendor"; printf '\xde\x10' > "$w/$card/config"; touch "$w/$card/reset"; echo disconnected > "$w/$card/drm/card0/card0-HDMI-A-2/status"
  ln -s /sys/bus/pci/drivers/nvidia "$w/$card/driver"
  printf 'Model: \t\t NVIDIA GeForce RTX 4060 Laptop GPU\nDevice Minor: \t 0\n' > "$w/driver/nvidia/gpus/0000:01:00.0/information"
  echo 'shut off' > "$w/world/state"; : > "$w/world/devices"
  echo '<domain/>' > "$w/home/.config/window-side/domain.xml"
  echo '{"vm":{"name":"fixture","memory_mib":4096,"vcpus":4},"disk":{"id":"fixture-disk","windows_partition_uuid":"fixture-uuid"},"gpu":{"address":"0000:01:00.0","ids":["10de:28a0"],"lend":true},"windows":{"user":"tester","refresh_hz":"60"}}' > "$w/home/.config/window-side/config.json"
  touch "$w/file"
  bwrap --unshare-all --as-pid-1 --die-with-parent --ro-bind /usr /usr --symlink usr/lib /lib --symlink usr/lib64 /lib64 --symlink usr/bin /bin --ro-bind-try /etc/ld.so.cache /etc/ld.so.cache \
    --proc /proc --ro-bind "$work/meminfo" /proc/meminfo --bind "$w/driver" /proc/driver --dev /dev --bind "$w/file" /dev/kvm --bind "$w/file" /dev/fixture --bind "$w/file" /dev/disk/by-id/fixture-disk \
    --bind "$w/file" /dev/nvidia0 --bind "$w/file" /dev/nvidiactl --bind "$w/file" /dev/nvidia-uvm --bind "$w/file" /dev/dri/card0 --bind "$w/file" /dev/dri/renderD129 \
    --bind "$w/sys" /sys --tmpfs /run --tmpfs /tmp --bind "$w/home" /home --bind "$w/world" /world --ro-bind "$work/bin" /fake --ro-bind "$work/hook" /hook --ro-bind "$work/xml" /xml \
    --ro-bind "$work/hook" /etc/libvirt/hooks/qemu.d/window-side-graphics --ro-bind "$binary" /ws --clearenv --setenv PATH /fake:/usr/bin --setenv HOME /home --setenv XDG_RUNTIME_DIR /run --setenv DBUS_SESSION_BUS_ADDRESS unix:path=/none \
    /usr/bin/bash -euo pipefail -c 'fail() { echo "'"$1"': $1" >&2; /ws status >&2; cat /world/virsh >&2; exit 1; }
      device=/'"$card"'; hdmi=$device/drm/card0/card0-HDMI-A-2/status
      owner() { basename "$(readlink $device/driver)"; }
      says() { [[ $(/ws status) == *"$1"* ]] || fail "status does not say: $1"; }
      # Windows must run, on the virtual display, with the card and its services as they were.
      kept() { [[ $(cat /world/state) == running && ! -s /world/devices ]] || fail "Windows did not start without the card"; [[ $(owner) == nvidia ]] || fail "the card moved"; says "$1 Windows uses the virtual display."; [[ ! -e /run/window-side-graphics ]] || fail "a service stayed off"; }
      '"$2"'
      /ws start || fail "the start failed"
      '"$3"
}
jobs=()
check() { lend_case "$@" & jobs+=($!); }
check free 'says "Windows gets the RTX at its next start. HDMI works again once Windows is off."' '
  [[ $(owner) == vfio-pci ]] || fail "the card stayed"; says "boot profile: gpu"; says "Windows has the RTX. HDMI works again once Windows is off."
  grep -qx "stop nvidia-powerd.service" /world/services || fail "NVIDIA helper was not paused"; ! grep -q "^start" /world/services || fail "helper came back too early"
  grep -qx "setmaxmem fixture 4096M --config" /world/virsh || fail "memory was not limited"
  /ws stop; [[ $(owner) == nvidia ]] || fail "the card did not come back"; grep -q "^start .*nvidia-powerd" /world/services || fail "helper did not come back"; says "Windows gets the RTX"'
check monitor 'echo connected > $hdmi' 'kept "A monitor is on HDMI, so Linux keeps the RTX."; echo disconnected > $hdmi; says "A monitor is on HDMI"; ! grep -q attach-device /world/virsh || fail "it tried anyway"'
check program 'sleep 60 3< /dev/nvidia0 & sleep 60 3< /dev/nvidiactl &' 'kept "sleep is using the RTX, so Linux keeps it."; ! grep -q attach-device /world/virsh || fail "it tried anyway"'
# Seen only by root, or too late for the first look.
check late-program 'echo "[[ -e /world/held ]] || { touch /world/held; tail -f /dev/null 3< /dev/dri/renderD129 > /dev/null 2>&1 & sleep 0.2; }" > /world/before-start' 'kept "tail is using the RTX, so Linux keeps it."'
check late-monitor 'echo "echo connected > $hdmi" > /world/before-start' 'kept "A monitor is on HDMI, so Linux keeps the RTX."'
check lost-card 'printf "\xff\xff" > $device/config' 'kept "Linux keeps the RTX, which failed earlier. Restart the computer to use it again."'
check broken-card 'echo "NVRM: Xid (PCI:0000:01:00): 119, pid=1, Timeout" > /world/kernel' 'kept "Linux keeps the RTX, which failed earlier. Restart the computer to use it again."'
check machine-error 'touch /world/machine-fails' 'kept "Windows could not take the RTX, so Linux keeps it."'
check missing-card 'rm -r $device' '[[ $(cat /world/state) == running ]] || fail "Windows did not start"; says "The graphics card was not found. Windows uses the virtual display."'
# A window of our own that opened the NVIDIA driver would keep the card from ever being lent.
check own-window '/ws; grep -qx "VK_LOADER_DRIVERS_DISABLE=\*nvidia\* __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json /ws" /world/env || fail "the window did not hide the driver"' ':'
# The GPU boot entry already gave the card away, and other machines are none of its business.
check other-machines 'sleep 60 3< /dev/nvidia0 &
  ! /hook fixture prepare begin - < /xml 2>/dev/null || fail "a card in use was let through"
  /hook other prepare begin - < /xml || fail "it stopped another machine"
  ln -sfn /sys/bus/pci/drivers/vfio-pci $device/driver; mv $device/drm /world/drm; /hook fixture prepare begin - < /xml || fail "it stopped the GPU boot entry"; mv /world/drm $device/drm; ln -sfn /sys/bus/pci/drivers/nvidia $device/driver' ':'
failed=0; for job in "${jobs[@]}"; do wait "$job" || failed=1; done
[[ $failed == 0 ]] || exit 1
echo 'Lending checks passed: hand-over and return, a monitor, programs, late changes, failed and missing cards, and starting without the card'
