#!/bin/bash
# check-image.sh VERSION: puts the finished image on a virtual card, runs the first start and a reflash, and starts the system in a container.
set -euo pipefail

version=$1
repo=$(cd "$(dirname "$0")/.." && pwd)
work=${NOVAX_WORK:-/srv/novax}
kernel=$work/root/var/tmp/kernel/out
image=$work/novax-$version.img
check=$work/check
card=$check/card.img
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
start() { # The image's own init, which ends in a harmless program instead of systemd
    unshare --mount --pid --fork bash -euc '
        mount --options ro "$1" "$2"
        mount --rbind /dev "$2/dev"
        mount --bind "$2/usr/bin/true" "$2/usr/lib/systemd/systemd"
        exec chroot "$2" /usr/lib/novax/init' - "${loop}p2" "$system"
}

rm -rf "$check"
mkdir -p "$system" "$data"
truncate --size=32G "$card"

echo "First start"
flash
start
sfdisk --verify --quiet "$loop" || fail "partition table"
[[ $(lsblk --noheadings --raw --output PARTLABEL "$loop" | xargs) == "novax-boot novax-system-a novax-system-b novax-data" ]] || fail "partitions"
[[ $(sfdisk --list-free --output Sectors --noheadings --quiet "$loop" | awk '{ sum += $1 } END { print sum + 0 }') -le 4096 ]] ||
    fail "the partitions do not fill the card"
mount "${loop}p4" "$data"
echo kept >"$data/kept"
detach

echo "Reflash"
flash
start
mount "${loop}p4" "$data"
[[ $(<"$data/kept") == kept ]] || fail "a new image removed the data"

echo "Boot partition"
mount --options ro "${loop}p1" "$system"
entry=$system/loader/entries/novax-$version.conf
field() { awk -v key="$1" '$1 == key { print $2 }' "$entry"; }
cmp "$system$(field linux)" "$kernel/Image" || fail "kernel"
cmp "$system$(field devicetree)" "$kernel/qcs8550-retroidpocket-rpnova.dtb" || fail "device tree"
grep --quiet " root=PARTUUID=$(lsblk --noheadings --output PARTUUID "${loop}p2") " "$entry" || fail "the boot entry names another system partition"
umount "$system"

echo "System partition"
mount --options ro "${loop}p2" "$system"
# shellcheck disable=SC2016
missing=$(chroot "$system" find /usr \( -path /usr/share/guestos -o -path /usr/share/steam -o -path /usr/share/novax \) -prune -o \
    -type f \( -name '*.so*' -o -perm /111 \) -exec ldd {} + 2>/dev/null |
    awk '/^\/.*:$/ { file = $1 } /not found/ { print file, $1 }')
[[ ! $missing ]] || fail "missing libraries:"$'\n'"$missing"
for program in pkexec newuidmap newgidmap; do
    [[ -u $system/usr/bin/$program ]] || fail "$program is not setuid root"
done
[[ $(getcap "$system/usr/bin/gamescope") == *cap_sys_nice* ]] || fail "gamescope may not raise its priority"

awk -F: '$2 !~ /^!?\*$/ { print $1 }' "$system/etc/shadow" | grep . && fail "accounts with a password"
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

((failed == 0)) && echo "novax-$version.img passes"
exit "$failed"
