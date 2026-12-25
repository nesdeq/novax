# Distributed under the terms of the GNU General Public License v2

EAPI=8

LLVM_COMPAT=( 23 )
PYTHON_COMPAT=( python3_{12..14} )

inherit flag-o-matic llvm-r2 python-any-r1

DESCRIPTION="Android graphics drivers that Steam's Lepton expects from the system"
HOMEPAGE="https://www.mesa3d.org https://github.com/ValveSoftware/Fossilize"

# Lepton's default system is Android 11.
API="30"
NDK="android-ndk-r28c"
LIBDRM="libdrm-2.4.133"
FOSSILIZE="556da9ff7d7616704dda515756219ab1dab693ec"
RAPIDJSON="8f4c021fa2f1e001d2376095928fc0532adf2ae6"
SRC_URI="
	https://archive.mesa3d.org/mesa-${PV}.tar.xz
	https://dl.google.com/android/repository/${NDK}-linux.zip
	https://dri.freedesktop.org/libdrm/${LIBDRM}.tar.xz
	https://github.com/ValveSoftware/Fossilize/archive/${FOSSILIZE}.tar.gz -> Fossilize-${FOSSILIZE}.tar.gz
	https://github.com/miloyip/rapidjson/archive/${RAPIDJSON}.tar.gz -> rapidjson-${RAPIDJSON}.tar.gz
"
S="${WORKDIR}/mesa-${PV}"

LICENSE="Apache-2.0 Apache-2.0-with-LLVM-exceptions BSD MIT SGI-B-2.0"
SLOT="0"
KEYWORDS="arm64"
# These are Android libraries.
RESTRICT="binchecks strip"

BDEPEND="
	${PYTHON_DEPS}
	app-alternatives/yacc
	app-arch/unzip
	dev-build/cmake
	dev-build/meson
	dev-build/ninja
	dev-util/glslang
	sys-devel/flex
	$(llvm_gen_dep '
		llvm-core/clang:${LLVM_SLOT}
		llvm-core/lld:${LLVM_SLOT}
		llvm-core/llvm:${LLVM_SLOT}
	')
	$(python_gen_any_dep '
		dev-python/mako[${PYTHON_USEDEP}]
		dev-python/packaging[${PYTHON_USEDEP}]
		dev-python/pyyaml[${PYTHON_USEDEP}]
	')
"

python_check_deps() {
	local package
	for package in mako packaging pyyaml; do
		python_has_version "dev-python/${package}[${PYTHON_USEDEP}]" || return
	done
}

pkg_setup() {
	llvm-r2_pkg_setup
	python-any-r1_pkg_setup
}

src_unpack() {
	local file toolchain="${NDK}/toolchains/llvm/prebuilt/linux-x86_64"
	for file in ${A}; do
		[[ ${file} == *.zip ]] || unpack "${file}"
	done
	# The NDK's compiler only runs on x86. Its headers and libraries work with any clang.
	unzip -q "${DISTDIR}/${NDK}-linux.zip" "${toolchain}/sysroot/*" "${toolchain}/lib/clang/*/lib/linux/*" || die
	mv "${toolchain}/sysroot" sysroot || die
	mkdir -p clang/lib || die
	mv "${toolchain}"/lib/clang/*/lib/linux clang/lib/ || die
	cp -R "$(clang -print-resource-dir)/include" clang/ || die
}

src_prepare() {
	default
	mkdir -p subprojects/packagecache || die
	cp "${DISTDIR}/${LIBDRM}.tar.xz" subprojects/packagecache/ || die
}

src_configure() {
	local -x CC=clang CXX=clang++
	filter-lto
	strip-unsupported-flags

	TARGET=( --target="aarch64-linux-android${API}" --sysroot="${WORKDIR}/sysroot" -resource-dir="${WORKDIR}/clang" )
	local target flags
	printf -v target "'%s', " "${TARGET[@]}"
	printf -v flags "'%s', " ${CFLAGS}
	cat > "${T}/android.ini" <<-EOF || die
		[binaries]
		c = ['clang', ${target}]
		cpp = ['clang++', ${target}]
		ar = 'llvm-ar'
		c_ld = 'lld'
		cpp_ld = 'lld'

		[built-in options]
		c_args = [${flags}]
		cpp_args = [${flags} '-fno-exceptions', '-fno-unwind-tables', '-fno-asynchronous-unwind-tables']
		c_link_args = ['-Wl,-s']
		cpp_link_args = ['-Wl,-s', '-static-libstdc++']

		[host_machine]
		system = 'android'
		cpu_family = 'aarch64'
		cpu = 'aarch64'
		endian = 'little'
	EOF
	# The flags above replace the environment's, which meson would apply to the build host's programs.
	env -u CFLAGS -u CXXFLAGS -u LDFLAGS -u CC -u CXX meson setup "${WORKDIR}/mesa" . \
		--cross-file "${T}/android.ini" \
		--prefix=/vendor --libdir=lib64 --buildtype=release --wrap-mode=nodownload \
		-Db_ndebug=true \
		-Dallow-fallback-for=libdrm \
		-Dandroid-libbacktrace=disabled \
		-Dandroid-strict=false \
		-Dandroid-stub=true \
		-Dbuild-tests=false \
		-Degl=enabled \
		-Dfreedreno-kmds=msm \
		-Dgallium-drivers=freedreno,zink \
		-Dgbm=enabled \
		-Dgbm-backends-path=/vendor/lib64 \
		-Dllvm=disabled \
		-Dplatform-sdk-version="${API}" \
		-Dplatforms=android \
		-Dvulkan-drivers=freedreno || die

	cmake -S "${WORKDIR}/Fossilize-${FOSSILIZE}" -B "${WORKDIR}/fossilize" -G Ninja \
		-DANDROID=ON \
		-DCMAKE_BUILD_TYPE=None \
		-DCMAKE_C_FLAGS="${TARGET[*]} ${CFLAGS} -DNDEBUG -DANDROID" \
		-DCMAKE_CXX_FLAGS="${TARGET[*]} ${CXXFLAGS} -DNDEBUG -DANDROID" \
		-DCMAKE_SHARED_LINKER_FLAGS="-fuse-ld=lld -static-libstdc++ -Wl,-s" \
		-DCMAKE_SYSTEM_NAME=Linux \
		-DCMAKE_SYSTEM_PROCESSOR=aarch64 \
		-DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY \
		-DFOSSILIZE_CLI=OFF \
		-DFOSSILIZE_RAPIDJSON_INCLUDE_PATH="${WORKDIR}/rapidjson-${RAPIDJSON}/include" \
		-DFOSSILIZE_TESTS=OFF || die
}

src_compile() {
	ninja -v -C "${WORKDIR}/mesa" || die
	ninja -v -C "${WORKDIR}/fossilize" VkLayer_fossilize || die
	# Android's libbinder_ndk has more functions than the NDK's copy.
	clang "${TARGET[@]}" ${CFLAGS} -fuse-ld=lld -Wl,-s,--unresolved-symbols=ignore-all \
		-o "${T}/novax-clipboard" "${FILESDIR}/clipboard.c" -lbinder_ndk || die
}

src_install() {
	# Lepton mounts every file below this directory to the same path in its container.
	local guest=/usr/share/guestos/android build="${WORKDIR}/mesa/src"
	insinto "${guest}/vendor/lib64"
	doins "${build}/gallium/targets/dri/libgallium_dri.so"
	doins "${build}/gbm/libgbm_mesa.so"
	doins "${build}/gbm/backends/dri/dri_gbm.so"
	insinto "${guest}/vendor/lib64/hw"
	newins "${build}/freedreno/vulkan/libvulkan_freedreno.so" vulkan.freedreno.so
	insinto "${guest}/vendor/lib64/egl"
	newins "${build}/egl/libEGL.so" libEGL_mesa.so
	newins "${build}/mesa/glapi/es1api/libGLESv1_CM.so" libGLESv1_CM_mesa.so
	newins "${build}/mesa/glapi/es2api/libGLESv2.so" libGLESv2_mesa.so
	insinto "${guest}/vendor/vulkan_layers"
	doins "${WORKDIR}/fossilize/layer/libVkLayer_fossilize.so"
	exeinto "${guest}/system/bin"
	doexe "${T}/novax-clipboard"

	# Lepton reads the layer's name here. The system's own Vulkan loader does not search this directory.
	insinto /usr/share/vulkan/lepton
	doins "${WORKDIR}/fossilize/layer/VkLayer_fossilize.json"
}
