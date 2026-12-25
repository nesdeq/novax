# Distributed under the terms of the GNU General Public License v2

EAPI=8

DESCRIPTION="x86 libraries and graphics drivers for programs that run through FEX"
HOMEPAGE="https://rootfs.fex-emu.gg/"

ARCH_PACKAGES="https://archive.archlinux.org/packages"
MESA="26.3.2-2-x86_64.pkg.tar.zst"
SRC_URI="
	https://rootfs.fex-emu.gg/ArchLinux/2026-08-11/ArchLinux.sqsh -> ArchLinux-2026-08-11.sqsh
	${ARCH_PACKAGES}/v/vulkan-freedreno/vulkan-freedreno-1%3A${MESA} -> vulkan-freedreno-${MESA}
	${ARCH_PACKAGES}/l/lib32-vulkan-freedreno/lib32-vulkan-freedreno-1%3A${MESA} -> lib32-vulkan-freedreno-${MESA}
	${ARCH_PACKAGES}/l/libdisplay-info/libdisplay-info-0.4.0-1-x86_64.pkg.tar.zst
	${ARCH_PACKAGES}/l/lib32-libdisplay-info/lib32-libdisplay-info-0.4.0-3-x86_64.pkg.tar.zst
	${ARCH_PACKAGES}/x/xcb-util-keysyms/xcb-util-keysyms-0.4.1-5-x86_64.pkg.tar.zst
	${ARCH_PACKAGES}/l/lib32-xcb-util-keysyms/lib32-xcb-util-keysyms-0.4.1-2-x86_64.pkg.tar.zst
"
S="${WORKDIR}/rootfs"

LICENSE="Apache-2.0 BSD GPL-2+ GPL-3+ LGPL-2.1+ MIT"
SLOT="0"
KEYWORDS="arm64"
RESTRICT="binchecks strip"
QA_PREBUILT="*"

BDEPEND="
	app-arch/zstd
	sys-fs/squashfs-tools[zstd]
"

# Arch packages that no library left in the image needs.
UNUSED_PACKAGES=(
	abseil-cpp aom appstream archlinux-keyring base binutils bison clang compiler-rt cryptsetup
	db5.3 fftw gcc gettext git glslang gnupg gpgme graphene gssdp gst-plugins-bad-libs
	gst-plugins-base-libs gstreamer gtk4 gupnp gupnp-igd hwdata hwloc iproute2 kbd lapack
	lib32-clang lib32-llvm lib32-mangohud lib32-spirv-llvm-translator libadwaita libavif
	libblake3 libclc libisl libnice libsecret libtool libxmlb linux linux-api-headers llvm
	mangohud onetbb openjpeg2 pacman perl perl-error perl-mailtools perl-timedate pinentry
	protobuf protobuf-c pulseaudio python python-autocommand python-contourpy python-cycler
	python-dateutil python-fonttools python-jaraco.collections python-jaraco.context
	python-jaraco.functools python-jaraco.text python-kiwisolver python-mako python-markupsafe
	python-matplotlib python-more-itertools python-numpy python-packaging python-pillow
	python-platformdirs python-ply python-pycparser python-pyparsing python-setuptools
	python-six python-wheel python-yaml qhull rav1e spirv-llvm-translator sudo svt-av1 systemd
	systemd-sysvcompat tpm2-tss vmaf webrtc-audio-processing-1 wine xdg-desktop-portal
	xdg-desktop-portal-gtk zenity
)
UNUSED_PATHS=(
	Unknown_Packages chroot chroot.py pkglist.x86_64.txt version
	etc/OpenCL etc/pacman.d
	usr/include usr/lib/modules
	usr/share/{doc,gir-1.0,gtk-doc,help,i18n,info,locale,man}
	usr/lib{,32}/lib{gallium-26.1.6,RusticlOpenCL}\*
	usr/lib{,32}/libvulkan_{asahi,broadcom,intel,lvp,nouveau,panfrost,radeon,virtio}.so
	usr/share/vulkan/icd.d/{asahi,broadcom,intel,lvp,nouveau,panfrost,radeon,virtio}_icd.\*
)

src_unpack() {
	unsquashfs -no-progress -no-xattrs -excludes -dest "${S}" \
		"${DISTDIR}/ArchLinux-2026-08-11.sqsh" "${UNUSED_PATHS[@]}" || die

	mkdir drivers || die
	local file
	for file in ${A}; do
		[[ ${file} == *.zst ]] || continue
		tar --extract --file="${DISTDIR}/${file}" --directory=drivers || die
	done
}

src_prepare() {
	default

	local package
	for package in "${UNUSED_PACKAGES[@]}"; do
		awk '/^%/ { files = $0 == "%FILES%"; next } files && /[^\/]$/' \
			"var/lib/pacman/local/${package}"-[0-9]*/files || die
	done > "${T}/unused" || die
	xargs --arg-file="${T}/unused" --delimiter='\n' rm --force -- || die
	rm --recursive var || die

	find usr/lib usr/lib32 -name '*.[ao]' -delete || die
	find . -type d -empty -delete || die

	cp --no-dereference --preserve=links,mode ../drivers/usr/lib/*.so* usr/lib/ || die
	cp --no-dereference --preserve=links,mode ../drivers/usr/lib32/*.so* usr/lib32/ || die
}

src_install() {
	# Steam's FEX tool expects it at this path.
	local target=/usr/share/guestos/fex-mesa
	dodir "${target%/*}"
	cp --archive "${S}" "${ED}${target}" || die
	fowners --recursive root:root "${target}"
}
