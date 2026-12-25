#!/bin/bash
# Creates the Gentoo build root in the VM from the inputs pinned in sources.lock.
set -euo pipefail

repo=$(cd "$(dirname "$0")/.." && pwd)
work=${NOVAX_WORK:-/srv/novax}
root=$work/root

if [[ -e $root/etc/gentoo-release ]]; then
    echo "$root already exists" >&2
    exit 1
fi

mkdir -p "$work/dl" "$root"
stage3=$(grep /stage3- "$repo/sources.lock" | "$repo/scripts/fetch.sh" "$work/dl")
packages=$(grep /gentoo- "$repo/sources.lock" | "$repo/scripts/fetch.sh" "$work/dl")

tar -xpf "$stage3" -C "$root" --xattrs-include='*.*' --numeric-owner
install -d "$root/var/db/repos/gentoo" "$root/novax"
tar -xf "$packages" -C "$root/var/db/repos/gentoo" --strip-components=1
rm -rf "$root/etc/portage"
ln -s /novax/portage "$root/etc/portage"
# arch-chroot passes the host's DNS settings on only if this file exists.
touch "$root/etc/resolv.conf"

# Link steps of large C++ packages need more memory than the VM has.
if [[ ! -e $work/swap ]]; then
    fallocate -l 12G "$work/swap"
    chmod 600 "$work/swap"
    mkswap --quiet "$work/swap"
fi
