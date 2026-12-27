#!/bin/bash
# Builds Proton from Valve's sources and the patches in proton/, inside Valve's build container.
set -euo pipefail

repo=$(cd "$(dirname "$0")/.." && pwd)
work=${NOVAX_WORK:-/srv/novax}
src=$work/proton/src
build=$work/proton/build
tool=$build/dist
fixes=$work/proton/armada/packages/armada-proton/game-fixes

tag=experimental-11.0-20261203b
commit=9b2d233cff80aa4070bcd0b75eb784bee7d691e4
armada=f76cd9dff17f6511448a36e336ea9a9fd850f2ef
image=registry.gitlab.steamos.cloud/proton/steamrt4/sdk/arm64-llvm@sha256:3a8199ffdd54c51f47e1b0d059e6fe583745214043f1f8c2e2e18377e72a3776
# Bug fix releases of what Proton uses: FFmpeg 7.1.6, Orc 0.4.44, GStreamer 1.28.9
declare -A newer=(
    [ffmpeg]=bfc1195a2bc9b3d88cd4d1fddfb23193a6ef08ee
    [gst-orc]=6b2ee01b87dcc11c3d9178e4b48728abf81195f8
    [gstreamer]=3ced45da096032bdac8e0922faa492a079c3180e
)
# Large trees of which Proton uses only these files
declare -A parts=(
    [openvr]="/bin/win32/openvr_api.dll /bin/win64/openvr_api.dll"
)

time=$(git -c safe.directory="$repo" -C "$repo" log -1 --format=%ct -- proton scripts/build-proton.sh)

mkdir -p "$src"
podman image exists "$image" || podman pull --quiet "$image"

fetch_tree() { # DIR URL COMMIT [FILE...]: without history, but with the submodules it pins, or only the FILEs
    local git=(git -C "$1" -c http.version=HTTP/1.1) attempt=1 key path name pin part
    if [[ ! -e $1/.git ]]; then
        git init --quiet "$1"
        "${git[@]}" remote add origin "$2"
    fi
    until "${git[@]}" cat-file -e "$3^{commit}" 2>/dev/null ||
        "${git[@]}" fetch --quiet --depth 1 ${4:+--filter=blob:none} origin "$3"; do
        ((attempt++ < 5)) || return 1
    done
    [[ ! ${4:-} ]] || "${git[@]}" sparse-checkout set --no-cone "${@:4}"
    "${git[@]}" checkout --quiet --force "$3"
    [[ -e $1/.gitmodules ]] || return 0
    "${git[@]}" submodule --quiet init
    while read -r key path; do
        name=${key#submodule.}
        # Not every entry has a commit. FEX's *-bins and GStreamer's medias are only for tests.
        pin=$("${git[@]}" rev-parse --quiet --verify ":$path") && [[ $path != *-bins && $path != */medias ]] || continue
        read -ra part <<<"${parts[$path]:-}"
        fetch_tree "$1/$path" "$("${git[@]}" config "submodule.${name%.path}.url")" "${newer[$path]:-$pin}" "${part[@]}"
    done < <("${git[@]}" config --file .gitmodules --get-regexp '\.path$')
}
fetch_tree "$src" https://github.com/ValveSoftware/Proton.git "$commit"
cd "$src"
git tag --force "$tag" >/dev/null

for patches in "$repo"/proton/patches/*; do
    tree=$src/${patches##*/}
    [[ $tree != "$src/proton" ]] || tree=$src
    git -C "$tree" checkout --quiet --force .
    git -C "$tree" clean --quiet --force -d
    for patch in "$patches"/*.patch; do
        git -C "$tree" apply --whitespace=nowarn "$patch"
    done
done
mkdir -p contrib
grep -E '/(wine-gecko|wine-mono|xalia)-' "$repo/sources.lock" | "$repo/scripts/fetch.sh" "$work/dl" | xargs cp --target-directory=contrib

# Armada's game fixes come without a license, so they are fetched instead of kept in this repository
fetch_tree "$work/proton/armada" https://github.com/armada-os/armada.git "$armada" /packages/armada-proton/game-fixes/

rm -rf "$build" "$work/proton/novax-proton"
mkdir -p "$build" "$work/proton/cargo"
fex=$(git -C FEX rev-parse HEAD)
cat >"$build/Makefile" <<EOF
SRCDIR := /proton/src
BUILD_NAME := novax Proton ${tag#experimental-}
INTERNAL_TOOL_NAME := novax-proton
TARGET_ARCH := arm64
FEX_VERSION := FEX-${fex:0:7}-novax
FEX_HASH := $({ echo "$fex"; cat "$repo"/proton/patches/FEX/*; } | sha1sum | cut -d ' ' -f 1)
include \$(SRCDIR)/Makefile.in
EOF
# The path and the host name end up in Proton's files, so they are the same on every machine.
podman run --rm --network=host --hostname=novax --volume "$work/proton:/proton" --workdir /proton/build \
    --env CARGO_HOME=/proton/cargo --env CARGO_REGISTRIES_CRATES_IO_PROTOCOL=sparse "$image" \
    make CONTAINER=1 BASE_SOURCE_DATE_EPOCH="$time" --jobs="$(nproc)" all

python3 -B "$fixes/compile.py" "$fixes/fixes" "$tool/game_fixes.json"
install -m 644 "$fixes"/{eac,game_fixes,launcher2k,prereqs}.py "$tool"
echo "$time $tag-novax" >"$tool/version"

for file in files/bin-arm64/{wine,wineserver} files/share/{fex-emu/Config.json,default_pfx_arm64/system.reg} \
    files/lib/wine/aarch64-unix/{ntdll,libarm64ecfex}.so files/lib/wine/aarch64-windows/{ntdll,libarm64ecfex,libwow64fex}.dll \
    files/lib/wine/{dxvk/{aarch64,i386}-windows/d3d11,vkd3d-proton/{aarch64,i386}-windows/d3d12core}.dll \
    files/lib/aarch64-linux-gnu/{libavcodec.so.61,gstreamer-1.0/lib{gstlibav,gstasf,gstdav1d}.so}; do
    [[ -s $tool/$file ]] || { echo "$file is missing" >&2; exit 1; }
done
python3 -B "$fixes/prereqs.py" --check-wine-gameinput "$tool/files/lib/wine/aarch64-windows/gameinput.dll"

# A first start on a file system that tells upper from lower case. Steam can't move a game with a path in two spellings.
prefix=$work/proton/prefix
rm -rf "$prefix"
mkdir "$prefix"
podman run --rm --network=none --volume "$tool:/tool:ro" --volume "$prefix:/prefix" --env HOME=/tmp \
    --env STEAM_COMPAT_DATA_PATH=/prefix --env STEAM_COMPAT_CLIENT_INSTALL_PATH=/steam "$image" \
    /tool/proton waitforexitandrun cmd.exe /c exit
[[ -e $prefix/pfx/drive_c/windows/system32/DriverStore/FileRepository ]] || { echo "the first start made no DriverStore" >&2; exit 1; }
doubled=$(find "$prefix" | sort --ignore-case | uniq --ignore-case --all-repeated)
[[ ! $doubled ]] || { echo "paths in two spellings:"$'\n'"$doubled" >&2; exit 1; }
rm -r "$prefix"

mv "$tool" "$work/proton/novax-proton"
