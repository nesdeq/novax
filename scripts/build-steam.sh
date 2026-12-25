#!/bin/bash
# Installs the Steam client pinned in steam/ with its own updater, into the home directory the image starts from.
set -euo pipefail

repo=$(cd "$(dirname "$0")/.." && pwd)
work=${NOVAX_WORK:-/srv/novax}
manifest=steam_client_linux_arm64_stable_linuxarm64
first=bins_linuxarm64_linuxarm64
feed=$work/dl/steam
home=$work/steam.new
steam=$home/.local/share/Steam

mkdir -p "$feed"
cp "$repo/steam/$manifest" "$feed"
# The updater takes the compressed archive (zipvz) where there is one. The first package is also unpacked here.
packages=$(awk -F'"' -v first="$first" '
    /^\t"/ { package = $2 }
    $2 == "file" || $2 == "zipvz" { url = "https://client-update.steamstatic.com/" $4 }
    $2 == "sha2" { plain = $4 "  " url }
    $2 == "sha2vz" { print $4 "  " url; if (package != first) plain = "" }
    /^\t}/ { if (plain) print plain; plain = "" }' "$feed/$manifest" | "$repo/scripts/fetch.sh" "$feed")

rm -rf "$home" "$work/steam"
mkdir -p "$steam"/{package,lib/aarch64-linux-gnu} "$home/.steam"
# A few links have backslashes in their paths, which only the updater can handle.
unzip -q "$(grep "/$first\.zip\.[^v]" <<<"$packages")" -x '*\\*' -d "$steam"
chmod 755 "$steam/steamrtarm64/steam"
# The ARM client runs outside its runtime, but needs these libraries from it. Copies, because an update replaces the runtime.
runtime=$(mktemp -d)
trap 'rm -rf "$runtime"' EXIT
tar -xf "$(grep /steam-runtime- "$repo/sources.lock" | "$repo/scripts/fetch.sh" "$work/dl")" -C "$runtime"
for library in libFLAC.so.8 libSDL2-2.0.so.0 libasyncns.so.0 libatk-1.0.so.0 libatk-bridge-2.0.so.0 libatspi.so.0 \
    libavahi-client.so.3 libavahi-common.so.3 libbrotlicommon.so.1 libbrotlidec.so.1 libcups.so.2 libgdk-x11-2.0.so.0 \
    libgdk_pixbuf-2.0.so.0 libgssapi_krb5.so.2 libgtk-x11-2.0.so.0 libibus-1.0.so.5 libk5crypto.so.3 libkrb5.so.3 \
    libkrb5support.so.0 libopenal.so.1 libpulse.so.0 libsndfile.so.1 libssh2.so.1 libvdpau.so.1 \
    pulseaudio/libpulsecommon-16.1.so; do
    cp "$runtime"/steam-runtime-steamrt-arm64/steamrt3c_platform_*/files/lib/aarch64-linux-gnu/"$library"* \
        "$steam/lib/aarch64-linux-gnu/${library##*/}"
done
for link in steam: root: sdk32:/linux32 sdk64:/linux64 sdkarm64:/linuxarm64 bin32:/ubuntu12_32; do
    ln -s "../.local/share/Steam${link#*:}" "$home/.steam/${link%:*}"
done
# In Deck mode Steam always goes back to a steamdeck channel. The session picks the ARM one when it starts Steam.
echo steamdeck_stable >"$steam/package/beta"
# Steam refuses to run as root.
chown -R nobody: "$home"

systemd-run --quiet --wait --collect --pipe --uid=nobody --setenv=HOME="$home" \
    --property=PrivateNetwork=yes --property=PrivateTmp=yes --working-directory="$feed" \
    bash -s "$steam" <<'EOF'
set -euo pipefail
python3 -m http.server --bind 127.0.0.1 8080 >/dev/null 2>&1 &
curl --silent --retry 10 --retry-connrefused --output /dev/null http://127.0.0.1:8080/
exec {screen}< <(exec Xvfb -displayfd 1 -screen 0 1280x960x24 -nolisten tcp 2>/dev/null)
read -r number <&"$screen"
export DISPLAY=:$number LD_LIBRARY_PATH=$1/steamrtarm64:$1/lib/aarch64-linux-gnu
# With -exitsteam it always ends with 254.
"$1/steamrtarm64/steam" -overridepackageurl http://127.0.0.1:8080 -steamdeck -clientbeta linux_arm64_stable -exitsteam ||
    [[ $? == 254 ]]
EOF

# Lines are "path,size;time;checksum". Directories and links have negative sizes.
while IFS=',;' read -r path size _; do
    [[ $size =~ ^[0-9]+$ ]] || continue
    [[ $(stat -Lc %s "$steam/$path") == "$size" ]]
done <"$steam/package/$manifest.installed"
[[ -e $steam/steamrtarm64/steamui.so ]]

rm -rf "$steam"/{logs,appcache/httpcache,appcache/cefdata,config/htmlcache,package/steam_client_metrics.bin} \
    "$home"/{.cache,.steam/{registry.vdf,steam.pid,steam.token}}
# Steam changes the password only in developer mode. The numbers are its own format: 3801 shows the advanced view of the
# performance menu, a00101 turns on variable refresh, which Steam otherwise turns off at every start.
mkdir -p "$steam/config"
cat >"$steam/config/config.vdf" <<'EOF'
"InstallConfigStore"
{
	"Software"
	{
		"Valve"
		{
			"Steam"
			{
				"Perf"
				{
					"GameProfiles"
					{
						"Global"
						{
							"0"
							{
								"0"		"3801"
							}
						}
						"App"
						{
							"769"
							{
								"0"
								{
									"0"		"a00101"
								}
							}
						}
					}
				}
			}
		}
	}
	"developer"
	{
		"DevModeEnabled"		"1"
	}
}
EOF
find "$home" \( -type s -o -type p \) -delete
mv "$home" "$work/steam"
