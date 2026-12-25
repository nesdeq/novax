# Distributed under the terms of the GNU General Public License v2

EAPI=8

CMAKE_BUILD_TYPE="Release"
LLVM_COMPAT=( 23 )
PYTHON_COMPAT=( python3_{12..14} )

inherit cmake flag-o-matic llvm-r2 python-any-r1

DESCRIPTION="Runs x86 and x86-64 programs on 64-bit Arm"
HOMEPAGE="https://fex-emu.com"

# Address, commit, path in the source tree
MODULES=(
	Cyan4973/xxHash e626a72bc2321cd320e953a0ccf1584cad60f363 External/xxhash
	FEX-Emu/drm-headers 3e49836995c1dcb3df709440ad2f270b569c6a5f External/drm-headers
	FEX-Emu/jemalloc 8436195ad5e1bc347d9b39743af3d29abee59f06 External/jemalloc_glibc
	FEX-Emu/rpmalloc ed227446afce6ff505b312bae1e10a3daaeeea39 External/rpmalloc
	KhronosGroup/Vulkan-Headers ee2ec5fd83dafce291024683b50dc89219333076 External/Vulkan-Headers
	Sonicadvance1/cpp-optparse 9f94388a339fcbb0bc95c17768eb786c85988f6e Source/Common/cpp-optparse
	ericniebler/range-v3 ca1388fb9da8e69314dda222dc7b139ca84e092f External/range-v3
	fmtlib/fmt c07e2aa4b130b4fd359a1c6455a5201b17af01fa External/fmt
	martinus/unordered_dense 3234af2c03549bc85656bfd3a86993bf1cd8aef1 External/unordered_dense
)
SYSROOT_FILE="ArchLinux-2026-08-11.sqsh"
SRC_URI="
	https://github.com/FEX-Emu/FEX/archive/refs/tags/FEX-${PV}.tar.gz
	https://rootfs.fex-emu.gg/ArchLinux/2026-08-11/ArchLinux.sqsh -> ${SYSROOT_FILE}
"
for ((i = 0; i < ${#MODULES[@]}; i += 3)); do
	SRC_URI+=" https://github.com/${MODULES[i]}/archive/${MODULES[i + 1]}.tar.gz"
	SRC_URI+=" -> ${MODULES[i]#*/}-${MODULES[i + 1]}.tar.gz"
done
unset i

S="${WORKDIR}/FEX-FEX-${PV}"

LICENSE="MIT BSD BSD-2 Boost-1.0"
SLOT="0"
KEYWORDS="arm64"

RDEPEND="
	app-emulation/fex-rootfs
	media-libs/alsa-lib
	media-libs/libglvnd[X]
	x11-libs/libdrm
"
DEPEND="
	${RDEPEND}
	dev-libs/openssl:=
	dev-libs/wayland
	x11-libs/libX11
	x11-libs/libXrandr
	x11-libs/libXrender
	x11-libs/libxcb
	$(llvm_gen_dep '
		llvm-core/clang:${LLVM_SLOT}=
		llvm-core/llvm:${LLVM_SLOT}=
	')
"
BDEPEND="
	${PYTHON_DEPS}
	sys-fs/squashfs-tools[zstd]
	virtual/pkgconfig
	$(llvm_gen_dep '
		llvm-core/clang:${LLVM_SLOT}
		llvm-core/lld:${LLVM_SLOT}
	')
"

# x86 programs link against these.
QA_PREBUILT="usr/share/fex-emu/GuestThunks*"

pkg_setup() {
	llvm-r2_pkg_setup
	python-any-r1_pkg_setup
}

src_unpack() {
	local i
	unpack "FEX-${PV}.tar.gz"
	for ((i = 0; i < ${#MODULES[@]}; i += 3)); do
		unpack "${MODULES[i]#*/}-${MODULES[i + 1]}.tar.gz"
		rmdir "${S}/${MODULES[i + 2]}" || die
		mv "${MODULES[i]#*/}-${MODULES[i + 1]}" "${S}/${MODULES[i + 2]}" || die
	done

	unsquashfs -no-progress -no-xattrs -dest sysroot "${DISTDIR}/${SYSROOT_FILE}" \
		lib lib64 usr/include usr/lib/gcc usr/lib{,32}/{\*.o,ld-linux\*,lib{c,gcc_s,m,mvec,stdc++}[._]\*} || die
}

src_prepare() {
	cmake_src_prepare

	local arch
	for arch in x86_32 x86_64; do
		cat > "${T}/${arch}.cmake" <<-EOF || die
			set(ENABLE_CLANG_THUNKS ON CACHE BOOL "")
			set(CMAKE_SYSROOT "${WORKDIR}/sysroot")
			include("${S}/Data/CMake/toolchain_${arch}.cmake")
		EOF
	done
}

src_configure() {
	local -x CC=clang CXX=clang++ AR=llvm-ar NM=llvm-nm RANLIB=llvm-ranlib
	# FEX turns on LTO itself.
	filter-lto
	strip-unsupported-flags
	append-cppflags -DNDEBUG

	local mycmakeargs=(
		-DBUILD_FEXCONFIG=OFF
		-DBUILD_TESTING=OFF
		-DBUILD_THUNKS=ON
		-DENABLE_CCACHE=OFF
		-DENABLE_CLANG_THUNKS=ON
		-DENABLE_GDB_SYMBOLS=OFF
		-DENABLE_OFFLINE_TELEMETRY=OFF
		-DOVERRIDE_HASH=89de358992ff7d14a789010f320d067866d9697d
		-DOVERRIDE_VERSION="FEX-${PV}"
		-DUSE_LINKER=lld
		-DX86_32_TOOLCHAIN_FILE="${T}/x86_32.cmake"
		-DX86_64_TOOLCHAIN_FILE="${T}/x86_64.cmake"
		-DX86_DEV_ROOTFS="${WORKDIR}/sysroot"
	)
	local package
	for package in fmt range-v3 unordered_dense xxhash; do
		mycmakeargs+=( "-DCMAKE_DISABLE_FIND_PACKAGE_${package}=ON" )
	done
	cmake_src_configure
}

src_compile() {
	# The x86 half is configured here, and the Arm flags do not apply to it.
	local -x CFLAGS= CXXFLAGS= CPPFLAGS= LDFLAGS=
	cmake_src_compile
}

src_install() {
	cmake_src_install
	insinto /usr/share/fex-emu
	doins "${FILESDIR}/Config.json"
	dostrip -x /usr/share/fex-emu
}
