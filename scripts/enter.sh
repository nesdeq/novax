#!/bin/bash
# Runs a command, or a shell, in the build root.
set -euo pipefail

repo=$(cd "$(dirname "$0")/.." && pwd)
work=${NOVAX_WORK:-/srv/novax}
root=$work/root

grep -qx "$work/swap" <(swapon --show=NAME --noheadings) || swapon "$work/swap"
mountpoint -q "$root" || mount --bind "$root" "$root"
mountpoint -q "$root/novax" || mount --bind "$repo" "$root/novax"

# A private mount namespace keeps parallel runs from covering each other's /tmp.
exec unshare --mount arch-chroot "$root" /usr/bin/env -i HOME=/root TERM="${TERM:-dumb}" /bin/bash -lc '"$@"' bash "${@:-bash}"
