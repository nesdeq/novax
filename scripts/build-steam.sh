#!/bin/bash
# Installs the Steam client pinned in steam/ with its own updater, into the home directory the image starts from.
set -euo pipefail

repo=$(cd "$(dirname "$0")/.." && pwd)
work=${NOVAX_WORK:-/srv/novax}
manifest=steam_client_linux_arm64_stable_linuxarm64
first=bins_linuxarm64_linuxarm64
feed=$work/dl/steam
home=$work/steam
steam=$home/.local/share/Steam

mkdir -p "$feed"
cp "$repo/steam/$manifest" "$feed"
# The updater takes the compressed archive (zipvz) where there is one. The first package is also unpacked here.
awk -F'"' -v first="$first" '
    /^\t"/ { package = $2 }
    $2 == "file" || $2 == "zipvz" { url = "https://client-update.steamstatic.com/" $4 }
    $2 == "sha2" { plain = $4 "  " url }
    $2 == "sha2vz" { print $4 "  " url; if (package != first) plain = "" }
    /^\t}/ { if (plain) print plain; plain = "" }' "$feed/$manifest" | "$repo/scripts/fetch.sh" "$feed"

rm -rf "$home"
mkdir -p "$steam"/{package,lib/aarch64-linux-gnu} "$home/.steam"
unzip -q "$feed/$first".zip.[!v]* -d "$steam"
chmod 755 "$steam/steamrtarm64/steam"
tar -xf "$work/dl/steam-runtime-steamrt-arm64.tar.xz" -C "$steam"
ibus=$(cd "$steam" && echo steam-runtime-steamrt-arm64/steamrt3c_platform_*/files/lib/aarch64-linux-gnu/libibus-1.0.so.5.*)
ln -s "../../$ibus" "$steam/lib/aarch64-linux-gnu/libibus-1.0.so.5"
for link in steam: root: sdk32:/linux32 sdk64:/linux64 sdkarm64:/linuxarm64 bin32:/ubuntu12_32 bin64:/ubuntu12_64; do
    ln -s "../.local/share/Steam${link#*:}" "$home/.steam/${link%:*}"
done
# In Deck mode Steam always goes back to a steamdeck channel. The session picks the ARM one when it starts Steam.
echo steamdeck_stable >"$steam/package/beta"
chown -R 1000:1000 "$home"

systemd-run --quiet --wait --collect --pipe --uid=1000 --gid=1000 --setenv=HOME="$home" \
    --property=PrivateNetwork=yes --property=PrivateTmp=yes --working-directory="$feed" \
    bash -s "$steam" <<'EOF'
set -euo pipefail
python3 -m http.server --bind 127.0.0.1 8080 >/dev/null 2>&1 &
curl --silent --retry 10 --retry-connrefused --output /dev/null http://127.0.0.1:8080/
exec {screen}< <(exec Xvfb -displayfd 1 -screen 0 1280x960x24 -nolisten tcp 2>/dev/null)
read -r number <&"$screen"
export DISPLAY=:$number LD_LIBRARY_PATH=$1/steamrtarm64:$1/lib/aarch64-linux-gnu
"$1/steamrtarm64/steam" -overridepackageurl http://127.0.0.1:8080 -steamdeck -clientbeta linux_arm64_stable -exitsteam
EOF

# Lines are "path,size;time;checksum". Directories and links have negative sizes.
while IFS=',;' read -r path size _; do
    [[ $size =~ ^[0-9]+$ ]] || continue
    [[ $(stat -Lc %s "$steam/$path") == "$size" ]]
done <"$steam/package/$manifest.installed"
[[ -e $steam/steamrtarm64/steamui.so ]]

rm -rf "$steam"/{logs,appcache/httpcache,appcache/cefdata,config/htmlcache,package/steam_client_metrics.bin} \
    "$home"/.steam/{registry.vdf,steam.pid,steam.token}
find "$home" \( -type s -o -type p \) -delete
