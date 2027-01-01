# Distributed under the terms of the GNU General Public License v2

EAPI=8

CRATES="
	accesskit@0.25.2
	accesskit_atspi_common@0.21.1
	accesskit_consumer@0.39.2
	accesskit_ios@0.2.2
	accesskit_macos@0.27.2
	accesskit_unix@0.24.1
	accesskit_windows@0.35.2
	adler2@2.0.1
	aead@0.5.2
	aes-gcm@0.10.3
	aes@0.8.4
	ahash@0.8.12
	aho-corasick@1.1.5
	anyhow@1.0.104
	arrayvec@0.7.8
	ash@0.38.0+1.3.281
	assert_matches@1.5.0
	async-broadcast@0.7.2
	async-channel@2.5.0
	async-executor@1.14.1
	async-io@2.6.0
	async-lock@3.4.2
	async-process@2.5.0
	async-recursion@1.2.0
	async-signal@0.2.14
	async-task@4.7.1
	async-trait@0.1.92
	atomic-waker@1.1.2
	atomig-macro@0.4.0
	atomig@0.4.3
	atspi-common@0.13.0
	atspi-proxies@0.13.0
	atspi@0.29.0
	autocfg@1.5.1
	base64@0.23.1
	base64ct@1.8.3
	bindgen@0.72.1
	bitflags@2.13.2
	block-buffer@0.10.4
	block-padding@0.3.3
	block2@0.5.1
	blocking@1.7.0
	bumpalo@3.20.3
	bytemuck@1.25.2
	bytemuck_derive@1.12.1
	byteorder-lite@0.1.0
	byteorder@1.5.1
	bytes@1.12.1
	cbc@0.1.2
	cc@1.9.0
	cesu8@1.1.0
	cexpr@0.6.0
	cfg-if@1.0.5
	chacha20@0.10.2
	chacha20@0.9.1
	chacha20poly1305@0.10.1
	cipher@0.4.4
	clang-sys@1.9.1
	cmake@0.1.58
	color@0.3.3
	combine@4.6.9
	concurrent-queue@2.5.0
	const-oid@0.9.6
	core-foundation-sys@0.8.7
	core-foundation@0.10.1
	core-graphics-types@0.2.0
	core-graphics@0.25.0
	core-text@22.0.0
	core_detect@1.0.0
	cpufeatures@0.2.17
	cpufeatures@0.3.1
	crc32fast@1.5.2
	cros-codecs@0.0.6
	crossbeam-utils@0.8.23
	crypto-common@0.1.7
	ctr@0.9.2
	curve25519-dalek-derive@0.1.1
	curve25519-dalek@4.1.3
	der@0.7.10
	derive_more-impl@2.1.1
	derive_more@2.1.1
	digest@0.10.7
	directories@6.0.0
	dirs-sys@0.5.0
	ecolor@0.37.0
	egui@0.37.0
	either@1.19.0
	emath@0.37.0
	embed-resource@3.0.12
	endi@1.1.1
	enumflags2@0.7.12
	enumflags2_derive@0.7.12
	epaint@0.37.0
	epaint_default_fonts@0.37.0
	equivalent@1.0.3
	errno@0.3.14
	euclid@0.22.14
	event-listener-strategy@0.5.4
	event-listener@5.4.2
	fastrand@2.5.0
	fdeflate@0.3.7
	fearless_simd@0.4.1
	fiat-crypto@0.2.9
	find-msvc-tools@0.1.15
	fixedbitset@0.5.9
	flate2@1.1.10
	flume@0.12.0
	foldhash@0.2.0
	font-types@0.12.7
	foreign-types-macros@0.2.4
	foreign-types-shared@0.3.1
	foreign-types@0.5.0
	futures-core@0.3.34
	futures-io@0.3.34
	futures-lite@2.6.1
	futures-task@0.3.34
	futures-util@0.3.34
	generic-array@0.14.7
	getrandom@0.2.17
	getrandom@0.3.4
	getrandom@0.4.3
	ghash@0.5.1
	glifo@0.3.0
	glob@0.3.4
	glow@0.17.0
	guillotiere@0.7.0
	harfrust@0.12.0
	hashbrown@0.17.1
	heck@0.5.0
	hermit-abi@0.5.3
	hex@0.4.3
	hkdf@0.12.4
	hmac@0.12.1
	http@1.5.0
	httparse@1.10.1
	if-addrs@0.15.0
	image-webp@0.2.5
	image@0.25.10
	indexmap@2.14.2
	inout@0.1.4
	itertools@0.13.0
	itertools@0.15.0
	itoa@1.0.18
	jni-sys-macros@0.4.1
	jni-sys@0.3.1
	jni-sys@0.4.1
	jni@0.21.1
	jobserver@0.1.34
	js-sys@0.3.106
	kurbo@0.13.1
	lazy_static@1.5.1
	libc@0.2.191
	libloading@0.8.9
	libm@0.2.16
	libredox@0.1.25
	libusb1-sys@0.7.0
	linebender_resource_handle@0.1.1
	linux-raw-sys@0.12.1
	lock_api@0.4.14
	log@0.4.34
	mdns-sd@0.21.6
	memchr@2.8.3
	memoffset@0.9.1
	minimal-lexical@0.2.1
	miniz_oxide@0.8.9
	miniz_oxide@0.9.1
	mio@1.2.4
	moxcms@0.8.1
	nasm-rs@0.3.2
	nohash-hasher@0.2.0
	nom@7.1.3
	num-bigint-dig@0.8.6
	num-integer@0.1.47
	num-iter@0.1.46
	num-traits@0.2.19
	objc-sys@0.3.5
	objc2-app-kit@0.2.2
	objc2-cloud-kit@0.2.2
	objc2-contacts@0.2.2
	objc2-core-data@0.2.2
	objc2-core-image@0.2.2
	objc2-core-location@0.2.2
	objc2-encode@4.1.0
	objc2-foundation@0.2.2
	objc2-link-presentation@0.2.2
	objc2-metal@0.2.2
	objc2-quartz-core@0.2.2
	objc2-symbols@0.2.2
	objc2-ui-kit@0.2.2
	objc2-uniform-type-identifiers@0.2.2
	objc2-user-notifications@0.2.2
	objc2@0.5.3
	once_cell@1.21.4
	opaque-debug@0.3.1
	openh264-sys2@0.9.10
	openh264@0.9.10
	option-ext@0.2.0
	ordered-stream@0.2.0
	parking@2.2.1
	parking_lot@0.12.5
	parking_lot_core@0.9.12
	paste@1.0.15
	peniko@0.6.1
	percent-encoding@2.3.2
	phf@0.14.0
	phf_generator@0.14.0
	phf_macros@0.14.0
	phf_shared@0.14.0
	pin-project-lite@0.2.19
	piper@0.2.5
	pkcs1@0.7.5
	pkcs8@0.10.2
	pkg-config@0.3.34
	png@0.18.1
	polling@3.11.0
	poly1305@0.8.0
	polycool@0.4.0
	polyval@0.6.2
	ppv-lite86@0.2.21
	prettyplease@0.2.37
	proc-macro-crate@3.5.0
	proc-macro2@1.0.107
	profiling@1.0.18
	proptest@1.12.0
	pxfm@0.1.30
	qrcodegen@1.8.0
	quick-error@2.0.1
	quote@1.0.47
	r-efi@5.3.0
	r-efi@6.0.0
	rand@0.10.3
	rand@0.8.8
	rand_chacha@0.3.1
	rand_core@0.10.1
	rand_core@0.6.4
	rand_xorshift@0.5.0
	raw-cpuid@11.6.0
	read-fonts@0.41.0
	readme-rustdocifier@0.1.1
	redox_syscall@0.5.18
	redox_users@0.5.3
	reed-solomon-simd@3.1.0
	regex-automata@0.4.18
	regex-syntax@0.8.11
	regex@1.13.1
	ring@0.17.14
	rpkg-config@0.1.2
	rsa@0.9.10
	rusb@0.9.4
	rustc-hash@2.1.3
	rustc_version@0.4.1
	rustix@1.1.6
	rustls-pki-types@1.15.1
	rustls-webpki@0.103.17
	rustls@0.23.47
	rustversion@1.0.23
	safe_arch@1.2.0
	same-file@1.0.6
	scopeguard@1.2.0
	sdl3-sys@0.7.3+SDL-3.4.20
	self_cell@1.3.0
	semver@1.0.28
	serde@1.0.230
	serde_core@1.0.230
	serde_derive@1.0.230
	serde_json@1.0.157
	serde_repr@0.1.21
	serde_spanned@1.1.2
	sha2@0.10.9
	shlex@1.3.0
	shlex@2.0.1
	signal-hook-registry@1.4.8
	signature@2.2.0
	simd-adler32@0.3.10
	siphasher@1.0.4
	skrifa@0.44.0
	slab@0.4.12
	slotmap@1.1.1
	smallvec@1.16.3
	socket-pktinfo@0.4.1
	socket2@0.6.5
	sonora-aec3@0.2.0
	sonora-agc2@0.2.0
	sonora-common-audio@0.2.0
	sonora-fft@0.2.0
	sonora-ns@0.2.0
	sonora-simd@0.2.0
	sonora@0.2.0
	spake2@0.4.0
	spin@0.9.9
	spki@0.7.3
	static_assertions@1.1.0
	strum@0.26.3
	strum_macros@0.26.4
	subtle@2.6.1
	syn@2.0.119
	syn@3.0.9
	system-configuration-sys@0.6.0
	system-configuration@0.8.0
	tempfile@3.27.0
	thiserror-impl@1.0.69
	thiserror-impl@2.0.21
	thiserror@1.0.69
	thiserror@2.0.21
	to_method@1.1.0
	tokio-macros@2.7.2
	tokio-stream@0.1.19
	tokio@1.54.2
	toml@1.1.8+spec-1.1.0
	toml_datetime@1.1.2+spec-1.1.0
	toml_edit@0.25.17+spec-1.1.0
	toml_parser@1.1.5+spec-1.1.0
	toml_writer@1.1.3+spec-1.1.0
	tracing-attributes@0.1.31
	tracing-core@0.1.36
	tracing@0.1.44
	typenum@1.20.1
	uds_windows@1.2.1
	unarray@0.1.4
	unicode-general-category@1.1.0
	unicode-ident@1.0.27
	unicode-properties@0.1.4
	unicode-segmentation@1.13.3
	unicode-xid@0.2.6
	universal-hash@0.5.1
	untrusted@0.9.0
	ureq-proto@0.7.1
	ureq@3.5.1
	utf8-zero@0.8.1
	uuid@1.28.0
	vcpkg@0.2.15
	vello_common@0.2.0
	vello_cpu@0.2.0
	version_check@0.9.5
	vswhom-sys@0.1.3
	vswhom@0.1.0
	walkdir@2.5.0
	wasi@0.11.1+wasi-snapshot-preview1
	wasip2@1.0.4+wasi-0.2.12
	wasm-bindgen-macro-support@0.2.129
	wasm-bindgen-macro@0.2.129
	wasm-bindgen-shared@0.2.129
	wasm-bindgen@0.2.129
	web-sys@0.3.72
	webpki-roots@1.0.12
	wide@1.7.1
	winapi-util@0.1.11
	windows-collections@0.3.2
	windows-core@0.62.2
	windows-future@0.3.2
	windows-implement@0.60.2
	windows-interface@0.59.3
	windows-link@0.2.1
	windows-numerics@0.3.1
	windows-result@0.4.1
	windows-strings@0.5.1
	windows-sys@0.45.0
	windows-sys@0.52.0
	windows-sys@0.61.2
	windows-targets@0.42.2
	windows-targets@0.52.6
	windows-threading@0.2.1
	windows@0.62.2
	windows_aarch64_gnullvm@0.42.2
	windows_aarch64_gnullvm@0.52.6
	windows_aarch64_msvc@0.42.2
	windows_aarch64_msvc@0.52.6
	windows_i686_gnu@0.42.2
	windows_i686_gnu@0.52.6
	windows_i686_gnullvm@0.52.6
	windows_i686_msvc@0.42.2
	windows_i686_msvc@0.52.6
	windows_x86_64_gnu@0.42.2
	windows_x86_64_gnu@0.52.6
	windows_x86_64_gnullvm@0.42.2
	windows_x86_64_gnullvm@0.52.6
	windows_x86_64_msvc@0.42.2
	windows_x86_64_msvc@0.52.6
	winnow@1.0.4
	winreg@0.56.0
	wit-bindgen@0.57.1
	zbus-lockstep-macros@0.5.2
	zbus-lockstep@0.5.2
	zbus@5.19.0
	zbus_macros@5.19.0
	zbus_names@4.3.5
	zbus_xml@5.2.1
	zcheapstr@1.1.0
	zerocopy-derive@0.7.35
	zerocopy-derive@0.8.63
	zerocopy@0.7.35
	zerocopy@0.8.63
	zeroize@1.9.1
	zlib-rs@0.6.8
	zmij@1.0.23
	zune-core@0.5.3
	zune-jpeg@0.5.15
	zvariant@5.15.1
	zvariant_derive@5.15.1
	zvariant_utils@4.2.0
"

RUST_MIN_VER="1.94.0"
# Any other type keeps the frame pointer in PyroWave
CMAKE_BUILD_TYPE="Release"

inherit cargo cmake desktop

# The commits that Nightjar's pyrowave-sdk.pin and the submodules of both projects name
PYROWAVE="a32b05e03d70826b19d4d11ff74fe166ed74371b"
GRANITE="53090429539bf3404250d18fe58db971f0907c04"
VOLK="47cddf7ed97b94118a08aacb548a411188e016cc"
VULKAN_HEADERS="6802bb4733b63ed5efd3adb308a6c885ef180ea1"
SDL="3.4.20"

DESCRIPTION="Streams games from a PC"
HOMEPAGE="https://github.com/RamazanKara/nightjar"
SRC_URI="
	https://github.com/RamazanKara/nightjar/archive/refs/tags/v${PV}.tar.gz -> ${P}.tar.gz
	https://github.com/libsdl-org/SDL/archive/refs/tags/release-${SDL}.tar.gz -> SDL-release-${SDL}.tar.gz
	https://github.com/Themaister/pyrowave/archive/${PYROWAVE}.tar.gz -> pyrowave-${PYROWAVE}.tar.gz
	https://github.com/Themaister/Granite/archive/${GRANITE}.tar.gz -> Granite-${GRANITE}.tar.gz
	https://github.com/zeux/volk/archive/${VOLK}.tar.gz -> volk-${VOLK}.tar.gz
	https://github.com/KhronosGroup/Vulkan-Headers/archive/${VULKAN_HEADERS}.tar.gz -> Vulkan-Headers-${VULKAN_HEADERS}.tar.gz
	${CARGO_CRATE_URIS}
"
S="${WORKDIR}/${P}/protocol"

LICENSE="GPL-3"
# Dependent crate licenses
LICENSE+="
	Apache-2.0 BSD BSD-2 Boost-1.0 CC0-1.0 ISC MIT MPL-2.0 OFL-1.1 Unicode-3.0 Unlicense ZLIB
"
SLOT="0"
KEYWORDS="arm64"

# The SDL inside of it opens most of these at runtime
RDEPEND="
	media-libs/alsa-lib
	media-libs/libde265
	media-libs/libglvnd[X]
	media-libs/libpulse
	media-libs/libva:=
	media-libs/opus
	media-libs/vulkan-loader
	media-video/ffmpeg:=[drm,vaapi,vulkan]
	media-video/pipewire:=
	virtual/libudev:=
	x11-libs/libX11
	x11-libs/libXScrnSaver
	x11-libs/libXcursor
	x11-libs/libXext
	x11-libs/libXfixes
	x11-libs/libXi
	x11-libs/libXrandr
	x11-libs/libXtst
	x11-libs/libdrm
"
DEPEND="
	${RDEPEND}
	dev-util/vulkan-headers
	x11-base/xorg-proto
"
BDEPEND="
	llvm-core/clang
	virtual/pkgconfig
"

CMAKE_USE_DIR="${WORKDIR}/pyrowave-${PYROWAVE}"
BUILD_DIR="${WORKDIR}/pyrowave-build"

src_prepare() {
	local granite="${CMAKE_USE_DIR}/Granite"
	rmdir vendor/sdl3-src/SDL || die
	mv "${WORKDIR}/SDL-release-${SDL}" vendor/sdl3-src/SDL || die
	mv "${WORKDIR}/Granite-${GRANITE}" "${granite}" || die
	rmdir "${granite}"/third_party/{volk,khronos/vulkan-headers} || die
	mv "${WORKDIR}/volk-${VOLK}" "${granite}/third_party/volk" || die
	mv "${WORKDIR}/Vulkan-Headers-${VULKAN_HEADERS}" "${granite}/third_party/khronos/vulkan-headers" || die

	# pyrowave-sdk.pin has one more, which only an encoder needs, and 0008 is for Android
	local patches="${WORKDIR}/${P}/app/src/main/jni/pyrowave-renderer/patches"
	pushd "${CMAKE_USE_DIR}" >/dev/null || die
	eapply "${patches}"/{000[3-7],0009,0010}-*.patch "${FILESDIR}"
	popd >/dev/null || die

	cmake_src_prepare
}

src_configure() {
	local mycmakeargs=(
		-DPYROWAVE_DEVEL=OFF
		-DPYROWAVE_UTILS=OFF
	)
	cmake_src_configure
	cargo_src_configure --locked --package nightjar-desktop
}

src_compile() {
	cmake_build pyrowave-shared
	cargo_src_compile
}

src_install() {
	# Nightjar looks for the library in its own folder
	exeinto "/usr/$(get_libdir)/nightjar"
	doexe "$(cargo_target_dir)/nightjar"
	newexe "${BUILD_DIR}/libpyrowave-shared.so" libpyrowave-shared.so
	dosym -r "/usr/$(get_libdir)/nightjar/nightjar" /usr/bin/nightjar

	local id="io.github.ramazankara.nightjar"
	domenu "desktop/packaging/linux/${id}.desktop"
	newicon -s 256 desktop/packaging/icons/256.png "${id}.png"
}
