#!/bin/bash
# Builds the kernel, its modules and the device tree in the build root, under /var/tmp/kernel/out.
set -euo pipefail

repo=$(cd "$(dirname "$0")/.." && pwd)
work=${NOVAX_WORK:-/srv/novax}
build=$work/root/var/tmp/kernel

rm -rf "$build"
mkdir -p "$build"/{linux,obj,out}
tar -xf "$work"/dl/linux-*.tar.xz -C "$build/linux" --strip-components=1
grep -o '^[^# ]*\.patch' "$repo/kernel/patches/series" | while read -r patch; do
    git -C "$build/linux" apply "$repo/kernel/patches/$patch"
done

make() {
    "$repo/scripts/enter.sh" env \
        KBUILD_BUILD_USER=novax KBUILD_BUILD_HOST=novax KBUILD_BUILD_VERSION=1 \
        KBUILD_BUILD_TIMESTAMP="$(date -ud "@$(stat -c %Y "$build/linux/Makefile")")" \
        make -C /var/tmp/kernel/linux O=/var/tmp/kernel/obj ARCH=arm64 LLVM=1 \
        KCFLAGS="-O3 -mtune=cortex-x3" KRUSTFLAGS=-Copt-level=3 "$@"
}

# The kernel enables these drivers for every Qualcomm chip by default. Later lines win.
awk '/^config /{print "# CONFIG_" $2 " is not set"}' \
    "$build"/linux/drivers/{clk,interconnect,pinctrl}/qcom/Kconfig* >"$build/obj/allconfig"
cat "$repo/kernel/config" >>"$build/obj/allconfig"
make KCONFIG_ALLCONFIG=/var/tmp/kernel/obj/allconfig alldefconfig

if grep '^CONFIG_' "$repo/kernel/config" | grep -vxFf "$build/obj/.config" ||
    sed -n 's/^# \(CONFIG_[A-Z0-9_]*\) is not set$/^\1=/p' "$repo/kernel/config" | grep -f - "$build/obj/.config"; then
    echo "the kernel did not accept the options above" >&2
    exit 1
fi

make -j"$(nproc)" Image modules qcom/qcs8550-retroidpocket-rpnova.dtb
make INSTALL_MOD_PATH=/var/tmp/kernel/out INSTALL_MOD_STRIP=1 modules_install
cp "$build"/obj/arch/arm64/boot/{Image,dts/qcom/qcs8550-retroidpocket-rpnova.dtb} "$build/out"
