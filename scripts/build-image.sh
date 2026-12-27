#!/bin/bash
# build-image.sh VERSION: assembles the system from the finished packages, kernel, Steam client and Proton, and writes the SD card image.
set -euo pipefail

version=$1
repo=$(cd "$(dirname "$0")/.." && pwd)
work=${NOVAX_WORK:-/srv/novax}
enter=$repo/scripts/enter.sh
root=$work/root
target=/var/tmp/target
kernel=$root/var/tmp/kernel/out
dtb=qcs8550-retroidpocket-rpnova.dtb
image=$work/novax-$version.img

cd "$repo"
time=$(git -c safe.directory="$repo" log -1 --format=%ct)
id() { # The same version always gets the same IDs
    uuidgen --sha1 --namespace @url --name "novax/$version/$1"
}

# Development files, documentation, translations, Python, which only build tools use, podman's remote client, and most widths and weights of Noto
mask=(
    /usr/include '*.a' '*.la' '/usr/*/pkgconfig' '/usr/*/cmake' /usr/share/aclocal /usr/share/vulkan/registry
    '/usr/bin/protoc*' '/usr/lib64/libprotoc.so*' /usr/share/wayland-protocols /usr/bin/podman-remote
    /usr/share/i18n /usr/share/locale
    /usr/share/doc /usr/share/gtk-doc /usr/share/info /usr/share/man
    /usr/share/bash-completion /usr/share/fish /usr/share/zsh
    '/usr/bin/*python*' /usr/bin/pip '/usr/lib/python*' '/usr/lib64/libpython*'
    '/usr/bin/g-ir-*' '/usr/*/gobject-introspection*' '/usr/*/girepository-1.0' /usr/share/gir-1.0
    '/usr/share/fonts/noto/*' '-/usr/share/fonts/noto/*-Regular.ttf' '-/usr/share/fonts/noto/*-Bold.ttf'
)
rm -rf "$root$target"
mkdir -p "$root$target"
"$enter" env ROOT="$target" INSTALL_MASK="${mask[*]}" FEATURES=-buildpkg \
    emerge --usepkgonly --with-bdeps=n --root-deps=rdeps @novax-base @novax-gaming

cd "$root$target"
cp -P ../../../usr/lib/gcc/*/*/lib{atomic,gcc_s,gomp,stdc++}.so.[0-9]* usr/lib64
cp -R "$kernel/lib/modules" usr/lib
rm -f usr/lib/modules/*/{build,source}
rsync -rlp --exclude=.DS_Store "$repo/system/" .
mkdir -p usr/share/novax usr/share/steam/compatibilitytools.d
cp -R --preserve=mode,links "$work/steam" usr/share/novax/steam
cp -R --preserve=mode,links "$work/proton/novax-proton" usr/share/steam/compatibilitytools.d
cat >usr/lib/os-release <<EOF
NAME=novax
ID=novax
ID_LIKE=gentoo
VERSION_ID=$version
VERSION_CODENAME=nova
VARIANT_ID=retroid-pocket-nova
BUILD_ID=$(date --utc --date="@$time" +%Y%m%d).$(git -c safe.directory="$repo" -C "$repo" rev-parse --short HEAD)
PRETTY_NAME="novax $version"
EOF

"$enter" env SOURCE_DATE_EPOCH="$time" systemd-sysusers --root="$target"
# The salt is fixed, so that the same commit always gives the same image.
"$enter" env SOURCE_DATE_EPOCH="$time" usermod --root "$target" --password "$("$enter" openssl passwd -6 -salt novax deck)" deck
mkdir -p usr/lib/locale
"$enter" localedef --prefix="$target" --inputfile=en_US --charmap=UTF-8 en_US.UTF-8
"$enter" env ROOT="$target" env-update
"$enter" systemd-hwdb --root="$target" --usr update
rm etc/udev/hwdb.bin
"$enter" systemctl --root="$target" preset-all
"$enter" systemctl --root="$target" --global preset-all

# The data partition replaces /var, so systemd creates what the packages expect there and have no rule for.
rm -rf var/{cache/edb,cache/ldconfig,db,lib/gentoo,lib/nftables,lib/portage}
find var -mindepth 1 -type d -printf 'd /%p %#m %U %G\n' -o -type l -printf 'L /%p - - - - %l\n' | sort |
    awk 'FNR == NR { if ($1 ~ /^[dDvqQL]/) known[$2]; next } !($2 in known)' <(cat usr/lib/tmpfiles.d/*.conf) - >"$root/var/tmp/novax-var.conf"
mv "$root/var/tmp/novax-var.conf" usr/lib/tmpfiles.d
find var -type f ! -name '.keep*' | while read -r file; do
    echo "/$file is on the data partition and would be missing" >&2
    exit 1
done
rm -rf var/*
# systemd wants to set these at every start, which fails on a read-only system.
install -d -m 755 srv
install -d -m 700 root/.ssh
chmod 555 .
: >etc/.updated
# systemd never starts with a clock older than this file, and mkfs.erofs gives it the time of the commit.
: >usr/lib/clock-epoch

rm -rf "$root/var/tmp/image"
mkdir "$root/var/tmp/image"
"$enter" mkfs.erofs --quiet -zzstd,level=12 -C65536 -T"$time" -U"$(id filesystem)" /var/tmp/image/system "$target"
size=$(stat -c %s "$root/var/tmp/image/system")
slot=$(awk -F= '/^slot_size=/ { print $2 }' "$repo/system/usr/lib/novax/init")
if ((size > $(numfmt --from=iec-i --suffix=B "$slot" | tr -d B))); then
    echo "the system needs $size bytes and does not fit into $slot" >&2
    exit 1
fi

mib=$((1 << 20))
boot_start=16
boot_size=256
system_start=$((boot_start + boot_size))
system_size=$(((size + mib - 1) / mib))
rm -f "$image"
truncate -s "$((system_start + system_size + 1))M" "$image"
sfdisk --quiet "$image" <<EOF
label: gpt
label-id: $(id disk)
start=${boot_start}MiB, size=${boot_size}MiB, type=uefi, name=novax-boot, uuid=$(id boot)
start=${system_start}MiB, size=${system_size}MiB, type=linux, name=novax-system-a, uuid=$(id system)
EOF
dd if="$root/var/tmp/image/system" of="$image" bs=1M seek="$system_start" conv=notrunc status=none

export SOURCE_DATE_EPOCH=$time
export MTOOLS_SKIP_CHECK=1
fat=$image@@${boot_start}M
# With the default cluster size there are fewer than the 65525 clusters of a FAT32, and macOS refuses to mount it.
mkfs.vfat --invariant -F 32 -s 4 -n NOVAX --offset $((boot_start * mib / 512)) "$image" $((boot_size * mib / 1024)) >/dev/null
mmd -i "$fat" ::loader ::loader/entries ::novax "::novax/$version"
mcopy -i "$fat" "$kernel"/{Image,"$dtb"} "::novax/$version"
mcopy -i "$fat" - "::loader/entries/novax-$version.conf" <<EOF
title      novax $version
version    $version
sort-key   novax
linux      /novax/$version/Image
devicetree /novax/$version/$dtb
options    root=PARTUUID=$(id system) rootfstype=erofs rootwait ro init=/usr/lib/novax/init quiet loglevel=3 systemd.show_status=0 console=tty0 vt.global_cursor_default=0 systemd.gpt_auto=0 allow_mismatched_32bit_el0 irqaffinity=0-2 fw_devlink.strict=1 pcie_ports=compat cgroup.memory=nokmem,nosocket ufshcd_core.uic_cmd_timeout=3000
EOF

# The system is compressed already, so a higher level only takes longer.
xz --force --keep --threads=0 -1 "$image"
cd "$work"
sha256sum "${image##*/}.xz" | tee "${image##*/}.xz.sha256"
