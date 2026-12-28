#!/usr/bin/env bash
# Runs the root side of setup as a pretend root in a sandbox: no real root, system file, service or disk is touched.
# Usage: tests/root-setup.sh [KEEP_DIR]   KEEP_DIR keeps what each case wrote, to compare two builds.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
binary=$(realpath "${WS_TEST_BINARY:-$root/target/ws}")
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
keep=${1:-$work/kept}
mkdir -p "$work/fake" "$keep"
# Every system program is this one script, which only writes down how it was called.
cat > "$work/fake/stand-in" <<'FAKE'
#!/usr/bin/bash
name=${0##*/}
echo "$name $*" >> /out/calls
case "$name" in
  id) echo 1000 ;;
  uname) echo 6.8-test ;;
  pacman) [[ $1 == -Qoq ]] && echo linux-test ;;
  limine-mkinitcpio) mkdir -p /boot/EFI/Linux; touch /boot/EFI/Linux/arch_linux-test.efi ;;
  limine-entry-tool) printf '/+Arch\n  //linux-test\n  //window-side-gpu\n' > /boot/limine.conf ;;
  findmnt) echo /real-esp ;;
esac
exit 0
FAKE
chmod +x "$work/fake/stand-in"
link() { mkdir -p "$1"; local tool; shift; for tool in "$@"; do ln -sf /fake/stand-in "$work/$case_name/bin/$tool"; done; }

# run_case NAME PLAN_JSON TOOLS... ; prints what ws printed, and leaves files, modes and calls in $keep/NAME.
run_case() {
  case_name=$1; local plan=$2; shift 2
  local out="$keep/$case_name"
  rm -rf "$out"; mkdir -p "$out" "$work/$case_name/bin" "$work/$case_name/etc/default" "$work/$case_name/boot" "$work/$case_name/lib" "$work/$case_name/esp/EFI/Microsoft/Boot/de"
  echo manager > "$work/$case_name/esp/EFI/Microsoft/Boot/bootmgfw.efi"; echo text > "$work/$case_name/esp/EFI/Microsoft/Boot/de/a.mui"
  link "$work/$case_name/bin" id systemctl udevadm systemd-tmpfiles usermod mount umount findmnt "$@"
  printf '%s' "$plan" > "$work/$case_name/plan.json"
  [[ -z ${PREPARE:-} ]] || (cd "$work/$case_name" && eval "$PREPARE")
  bwrap --unshare-all --uid 0 --gid 0 --ro-bind /usr /usr --symlink usr/lib /lib --symlink usr/lib64 /lib64 --symlink usr/bin /bin --proc /proc --dev /dev --tmpfs /run --tmpfs /tmp \
    --bind "$work/$case_name/etc" /etc --bind "$work/$case_name/boot" /boot --bind "$work/$case_name/lib" /var/lib --tmpfs /usr/local/lib --ro-bind "$work/$case_name/esp" /real-esp \
    --ro-bind "$work/fake" /fake --ro-bind "$work/$case_name/bin" /bins --ro-bind "$work/$case_name/plan.json" /plan.json --bind "$out" /out --ro-bind "$binary" /ws \
    --ro-bind-try /etc/ld.so.cache /etc/ld.so.cache --clearenv --setenv PATH /bins:/usr/bin --setenv HOME /tmp --setenv PKEXEC_UID "${CALLER:-1000}" \
    /usr/bin/bash -c '/ws setup root /plan.json > /out/printed 2> /out/error; code=$?
      cd /; find etc/udev etc/libvirt etc/tmpfiles.d etc/limine-entry-tool.d etc/mkinitcpio.conf.d etc/pacman.d etc/default etc/grub.d etc/initramfs-tools etc/dracut.conf.d etc/systemd etc/conf.d usr/local/lib boot var/lib run/window-side-esp -type f 2>/dev/null | sort | while read -r f; do echo "$(stat -c %a "$f") $(sha256sum "$f")"; done > /out/files; exit $code'
}
fail() { echo "$1" >&2; for f in printed error calls files; do echo "--- $f" >&2; cat "$keep/$case_name/$f" >&2 2>/dev/null || true; done; exit 1; }
same_file() { grep -q " $2\$" "$keep/$1/files" || fail "Missing $2"; }

file='{"path":"/etc/tmpfiles.d/10-window-side-looking-glass.conf","contents":"frame\n","mode":420}'
base='{"user":"tester","distro":"arch","packages":["libvirt"],"groups":["kvm"],"files":['$file'],"virtualDisk":null,"gpuKernel":null,"bootProfile":null}'

run_case plain "$base" pacman || fail 'A plain plan failed'
[[ $(jq -c . "$keep/plain/printed") == '{"gpuEntry":null,"normalEntry":null}' ]] || fail 'Unexpected entries'
grep -qx 'pacman -S --needed --noconfirm libvirt' "$keep/plain/calls" && grep -qx 'usermod -aG kvm tester' "$keep/plain/calls" && grep -q 'enable --now libvirt-guests.service' "$keep/plain/calls" || fail 'A step is missing'
grep -q '^644 .*etc/tmpfiles.d/10-window-side-looking-glass.conf$' "$keep/plain/files" || fail 'Wrong mode'

limine=$(jq -c '.gpuKernel="linux-test" | .bootProfile={loader:"limine",initramfs:"mkinitcpio",kernel:"linux-test",source:"/etc/default/limine",entry:"",contents:""}' <<< "$base")
PREPARE='touch etc/default/limine' run_case limine "$limine" pacman limine-mkinitcpio limine-entry-tool || fail 'The Limine plan failed'
[[ $(jq -r '.normalEntry+" "+.gpuEntry' "$keep/limine/printed") == 'Arch/linux-test Arch/window-side-gpu' ]] || fail 'Wrong Limine entries'

disk=$(jq -c '.virtualDisk={diskGuid:"11111111-2222-3333-4444-555555555555",espPartUuid:"21111111-2222-3333-4444-555555555555",windowsPartUuid:"31111111-2222-3333-4444-555555555555",windowsSectors:409600}' <<< "$base")
run_case disk "$disk" pacman || fail 'The shared-drive plan failed'
[[ $(stat -c %s "$work/disk/lib/window-side/header.img") == 273678336 && $(stat -c %s "$work/disk/lib/window-side/footer.img") == 1048576 ]] || fail 'Wrong disk parts'
# Joined with an empty Windows between them, the parts must be one valid disk with the real identities.
{ cat "$work/disk/lib/window-side/header.img"; head -c 209715200 /dev/zero; cat "$work/disk/lib/window-side/footer.img"; } > "$work/joined.img"
sfdisk --json "$work/joined.img" | jq -e '.partitiontable | (.id|ascii_downcase)=="11111111-2222-3333-4444-555555555555" and (.partitions|length)==2 and .partitions[1].start==534528 and .partitions[1].size==409600 and (.partitions[1].uuid|startswith("3111"))' > /dev/null || fail 'The virtual disk is not valid'
same_file disk run/window-side-esp/EFI/Boot/bootx64.efi; same_file disk run/window-side-esp/EFI/Microsoft/Boot/de/a.mui

refuse() { local name=$1 plan=$2 why=$3; if run_case "$name" "$plan" pacman; then fail "$name was accepted"; fi; grep -q "$why" "$keep/$name/error" || fail "$name failed for another reason"; ! grep -q 'pacman -S\|usermod\|systemctl' "$keep/$name/calls" 2>/dev/null || fail "$name changed the system first"; }
CALLER=1001 refuse other-user "$base" 'belongs to another user'
refuse sudoers "$(jq -c '.files[0].path="/etc/sudoers"' <<< "$base")" 'Refusing to write'
refuse stale-boot "$limine" 'Boot configuration changed'
if PREPARE='ln -s /var/lib etc/tmpfiles.d' run_case linked "$base" pacman; then fail 'Wrote through a symlink'; fi
grep -q 'through a symlink' "$keep/linked/error" || fail 'The symlink was not named'
echo 'Root setup checks passed: files, modes, Limine twin, virtual disk, and refusal of other users, paths, stale boots and symlinks'
