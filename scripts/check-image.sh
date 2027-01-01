#!/bin/bash
# check-image.sh VERSION: puts the finished image on a virtual card, runs the first start, a reflash and a start from internal storage, and starts the system in a container.
set -euo pipefail

version=$1
repo=$(cd "$(dirname "$0")/.." && pwd)
work=${NOVAX_WORK:-/srv/novax}
kernel=$work/root/var/tmp/kernel/out
image=$work/novax-$version.img
check=$work/check
card=$check/card.img
internal=$check/internal.img
system=$check/system
data=$check/data
machine=novax-check
# These need the Nova's hardware
absent='novax-session|novax-sensors|scx|inputplumber|steamos-manager|bluetooth'

failed=0
fail() {
    echo "FAILED: $*" >&2
    failed=1
}
detach() {
    machinectl terminate "$machine" 2>/dev/null || true
    while systemctl --quiet is-active "$machine"; do :; done
    mountpoint --quiet "$system" && umount "$system"
    mountpoint --quiet "$data" && umount "$data"
    [[ ! ${loop:-} ]] || losetup --detach "$loop"
    loop=
}
trap detach EXIT

flash() {
    dd if="$image" of="$card" bs=1M conv=notrunc status=none
    loop=$(losetup --find --show --partscan "$card")
}
start() { # PARTITION. The image's own init, which ends by naming the partition mounted at /boot instead of starting systemd
    unshare --mount --pid --fork bash -euc '
        mount --options ro "$1" "$2"
        mount --rbind /dev "$2/dev"
        mount --bind "$2/usr/bin/findmnt" "$2/usr/lib/systemd/systemd"
        exec chroot "$2" /usr/lib/novax/init --noheadings --output SOURCE /boot' - "$1" "$system"
}

rm -rf "$check"
mkdir -p "$system" "$data"
truncate --size=32G "$card"

echo "First start"
flash
[[ $(start "${loop}p2") == "${loop}p1" ]] || fail "the first start"
sfdisk --verify --quiet "$loop" || fail "partition table"
[[ $(sfdisk --dump "$loop" | awk -F'"' '/name=/ { print $2 }' | xargs) == "novax-boot novax-system-a novax-system-b novax-data" ]] ||
    fail "partitions"
# Only the gap in front of the first partition is free.
[[ $(sfdisk --list-free --quiet "$loop" | awk 'NR > 1 { print $1 }') == 2048 ]] || fail "the partitions do not fill the card"
# 272 MiB and two slots of 8 GiB. Cards in use have their data there.
[[ $(partx --show --noheadings --output START --nr 4 "$loop" | xargs) == 34111488 ]] || fail "the data partition starts elsewhere, so an update would format it"
mount "${loop}p4" "$data"
echo kept >"$data/kept"
detach

echo "Internal storage"
truncate --size=32G "$internal"
loop=$(losetup --find --show --partscan --sector-size 4096 "$internal")
# As on the Nova: larger sectors, and partitions of the vendor in front
sfdisk --quiet "$loop" <<<$'label: gpt\nname=vendor-a, size=64MiB\nname=vendor-b, size=64MiB\nname=novax-boot, size=256MiB\nname=novax-system-a, size=8GiB\nname=novax-system-b, size=8GiB\nname=novax-data'
dd if=/dev/urandom of="${loop}p1" bs=1M count=64 status=none
dd if=/dev/urandom of="${loop}p2" bs=1M count=64 status=none
mkfs.vfat "${loop}p3" >/dev/null
read -r first sectors < <(partx --show --noheadings --output START,SECTORS --nr 2 "$image")
dd if="$image" of="${loop}p4" bs=1M iflag=skip_bytes,count_bytes skip=$((first * 512)) count=$((sectors * 512)) status=none
state() { sfdisk --dump "$loop" && sha256sum "${loop}p1" "${loop}p2"; }
before=$(state)
[[ $(start "${loop}p4") == "${loop}p3" ]] || fail "a start from internal storage"
[[ $(e2label "${loop}p6") == novax-data ]] || fail "the data partition on internal storage"
[[ $(state) == "$before" ]] || fail "a start changed the vendor's part of the internal storage"
sfdisk --quiet --delete "$loop" 6
before=$(state)
! start "${loop}p4" &>/dev/null || fail "a start without a data partition on internal storage"
[[ $(state) == "$before" ]] || fail "a start without a data partition changed the internal storage"
detach
rm "$internal"

echo "Reflash"
flash
[[ $(start "${loop}p2") == "${loop}p1" ]] || fail "a start after a new image"
mount "${loop}p4" "$data"
[[ $(<"$data/kept") == kept ]] || fail "a new image removed the data"

echo "Damaged data partition"
umount "$data"
dd if=/dev/zero of="${loop}p4" bs=1024 seek=1 count=1 conv=notrunc status=none # The first superblock
[[ $(start "${loop}p2") == "${loop}p1" ]] || fail "a start with a damaged superblock"
mount "${loop}p4" "$data"
[[ $(<"$data/kept") == kept ]] || fail "a damaged superblock removed the data"

echo "Boot partition"
report=$(fsck.vfat -n "${loop}p1" 2>&1) && [[ $report != *Warning* ]] || fail "boot partition: $report"
mount --options ro "${loop}p1" "$system"
entry=$system/loader/entries/novax-$version.conf
field() { awk -v key="$1" '$1 == key { print $2 }' "$entry"; }
cmp "$system$(field linux)" "$kernel/Image" || fail "kernel"
cmp "$system$(field devicetree)" "$kernel/qcs8550-retroidpocket-rpnova.dtb" || fail "device tree"
grep --quiet --ignore-case " root=PARTUUID=$(sfdisk --part-uuid "$loop" 2) " "$entry" || fail "the boot entry names another system partition"
umount "$system"

echo "System partition"
mount --options ro "${loop}p2" "$system"
missing() { # LIBRARY_PATH FIND_ARGUMENT...
    local path=$1
    shift
    # ldd fails for scripts, and then so does find.
    { chroot "$system" env LD_LIBRARY_PATH="$path" find "$@" -type f \( -name '*.so*' -o -perm /111 \) -exec ldd {} + 2>/dev/null || true; } |
        awk '/^\/.*:$/ { file = $1 } /not found/ { print file, $1 } END { if (!file) print "nothing checked" }'
}
# Only programs that know where to find systemd's other library load libsystemd-core.
libraries=$(missing "" /usr \( -path /usr/share/guestos -o -path /usr/share/steam -o -path /usr/share/novax -o -name 'libsystemd-core-*' \) -prune -o)
[[ ! $libraries ]] || fail "missing libraries:"$'\n'"$libraries"
steam=/usr/share/novax/steam/.local/share/Steam
# Steam contains a few libraries that nothing uses, and these belong to them.
libraries=$(missing "$steam/steamrtarm64:$steam/lib/aarch64-linux-gnu" "$steam/steamrtarm64" -name pv-runtime -prune -o |
    awk '$2 !~ /^libav(codec\.so\.61|util\.so\.59)$/')
[[ ! $libraries ]] || fail "missing libraries of Steam:"$'\n'"$libraries"
for program in sudo pkexec newuidmap newgidmap; do
    [[ -u $system/usr/bin/$program ]] || fail "$program is not setuid root"
done
[[ $(getcap "$system/usr/bin/gamescope") == *cap_sys_nice* ]] || fail "gamescope may not raise its priority"

[[ $(awk -F: '$2 !~ /^(\*|!\*?)$/ { print $1 }' "$system/etc/shadow") == deck ]] || fail "another account than deck has a password, or deck has none"
grep --quiet '"DevModeEnabled"[[:space:]]*"1"' "$system$steam/config/config.vdf" || fail "Steam's developer mode is off"
grep --quiet '"0"[[:space:]]*"a00101"' "$system$steam/config/config.vdf" || fail "variable refresh is off"
# The two places in Steam's client that steam-preload looks for
for code in '\x00\x10\x40\xb9\x1f\xe4\x03\x71' '\x01\x10\x40\xb9\x3f\x00\x15\x6b\x94\xd2\x80\x9a'; do
    LC_ALL=C grep --quiet --text --perl-regexp "$code" "$system$steam/steamrtarm64/steamclient.so" || fail "novax Proton is not Steam's default"
done
# openssl opens files with fopen64(), like Steam's web helper
chroot "$system" env LD_PRELOAD=/usr/lib64/libsteam-preload.so \
    bash -c 'for file in "$0"/steamui/chunk~*.js; do (exec -a steamwebhelper openssl enc -in "$file"); done' "$steam" |
    grep --fixed-strings 'label:`Frame Generation`' >/dev/null || fail "Steam's interface has no switch for frame generation"
[[ $(chroot "$system" nightjar --version) == Nightjar\ * ]] || fail "Nightjar does not start"
[[ ! -s $system/etc/machine-id ]] || fail "machine ID"
keys=$(find "$system" -name 'ssh_host_*_key' -o -name authorized_keys -o -name loginusers.vdf)
[[ ! $keys ]] || fail "keys or logins: $keys"
names=(-e "$repo" -e "$work" -e "$(hostname)")
[[ ! ${SUDO_USER:-} ]] || names+=(-e "/home/$SUDO_USER" -e "$(getent passwd "$SUDO_USER" | cut -d: -f6)")
found=$(find "$system" -xdev -type f -print0 | xargs -0 --max-procs="$(nproc)" --max-args=500 grep --files-with-matches --fixed-strings "${names[@]}" || true)
[[ ! $found ]] || fail "names of the build machine in:"$'\n'"$found"

echo "Services"
systemd-run --quiet --unit="$machine" --collect --service-type=notify --property=TimeoutStartSec=infinity --property=Delegate=yes \
    systemd-nspawn --quiet --keep-unit --machine="$machine" --boot --notify-ready=yes --private-network \
    --directory="$system" --read-only --link-journal=no --timezone=off --resolv-conf=off \
    --bind="$data:/home" --bind="$data/.novax/var:/var" --overlay="$system/etc:$data/.novax/etc:/etc"
mapfile -t services < <(systemctl --machine="$machine" list-units --state=failed,auto-restart --plain --no-legend |
    awk -v absent="^($absent)[.@]" '$1 !~ absent { print $1 }')
if ((${#services[@]})); then
    fail "services: ${services[*]}"
    journalctl --machine="$machine" --boot --no-pager "${services[@]/#/--unit=}"
fi
systemctl --machine="$machine" start polkit
warnings=$(journalctl --machine="$machine" --boot --no-pager --quiet --output=cat --unit=polkit --priority=warning)
[[ ! $warnings ]] || fail "polkit: $warnings"

run() {
    systemd-run --quiet --machine="$machine" --pipe --wait --collect "$@"
}
action=$(run busctl call org.freedesktop.UPower /org/freedesktop/UPower org.freedesktop.UPower GetCriticalAction)
[[ $action == 's "PowerOff"' ]] || fail "with an empty battery the system does: $action"
run --uid=deck bash -c '/usr/bin/steamos-polkit-helpers/steamos-set-timezone Asia/Tokyo; exit $?' &&
    [[ $(run readlink /etc/localtime) == */Asia/Tokyo ]] || fail "Steam cannot set the time zone"
[[ $(run --uid=deck bash -lc 'uv --version && echo "$PATH"') == uv\ *$'\n'/home/deck/.local/bin:* ]] || fail "uv or its programs are not found"

echo "Password"
steam_sets() { # ARGUMENT... with the input of Steam's dialog
    # pkexec refuses a program whose parent is the first process, so a shell stays in between
    run --uid=deck bash -c 'steamos-passwd "$@"; exit $?' - "$@" &>/dev/null
}
login() { # USER PASSWORD COMMAND...
    printf '#!/bin/bash\necho %q\n' "$2" >"$data/askpass"
    chmod 755 "$data/askpass"
    run --setenv=SSH_ASKPASS=/home/askpass --setenv=SSH_ASKPASS_REQUIRE=force \
        ssh -o LogLevel=ERROR -o NumberOfPasswordPrompts=1 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
        "$1@localhost" "${@:3}" </dev/null 2>/dev/null
}
[[ $(login deck deck 'echo deck | sudo --stdin id --user') == 0 ]] || fail "deck cannot use sudo over SSH"
! login deck deck sudo --non-interactive true || fail "sudo asks for no password"
! login deck '' true || fail "deck can log in without a password"
! login root deck true || fail "root can log in over SSH"
steam_sets --has-password || fail "Steam does not see the password"
! steam_sets --current-password <<<$'wrong\nsecond' || fail "a password can be changed without knowing it"
! steam_sets <<<second || fail "a password can be replaced without the current one"
steam_sets --current-password <<<$'deck\nsecond' || fail "Steam cannot change the password"
! login deck deck true || fail "the old password still works"
login deck second true || fail "the new password does not work"

echo "Gamepad"
inputs=$(awk '/^ *evdev:/ { wanted = 1 } wanted && sub(/^ *name: /, "") { print; wanted = 0 }' \
    "$system/usr/share/inputplumber/devices/50-retroid_pocket_nova.yaml")
[[ $inputs ]] || fail "InputPlumber's profile names no input device"
while read -r input; do
    grep --quiet --text --fixed-strings "$input" "$kernel/qcs8550-retroidpocket-rpnova.dtb" ||
        fail "InputPlumber waits for '$input', which the device tree does not name"
done <<<"$inputs"

((failed == 0)) && echo "novax-$version.img passes"
exit "$failed"
