# Distributed under the terms of the GNU General Public License v2

EAPI=8

CRATES="
	aho-corasick@1.1.5
	anstyle@1.0.14
	anyhow@1.0.104
	async-trait@0.1.92
	autocfg@1.5.1
	bindgen@0.73.2
	bitfield-struct@0.13.0
	bitflags@2.13.2
	bumpalo@3.20.3
	bytes@1.12.1
	cecd-proxy@0.4.0
	cexpr@0.6.0
	cfg-expr@0.20.10
	cfg-if@1.0.5
	cfg_aliases@0.2.2
	clang-sys@1.9.1
	clap@4.6.7
	clap_builder@4.6.7
	clap_derive@4.6.7
	clap_lex@1.1.1
	config@0.15.27
	const-random-macro@0.1.16
	const-random@0.1.18
	crunchy@0.2.4
	dispatch2@0.3.1
	dlv-list@0.5.2
	either@1.19.0
	endi@1.1.1
	equivalent@1.0.3
	errno@0.3.14
	fastrand@2.5.0
	futures-channel@0.3.34
	futures-core@0.3.34
	futures-executor@0.3.34
	futures-io@0.3.34
	futures-macro@0.3.34
	futures-sink@0.3.34
	futures-task@0.3.34
	futures-util@0.3.34
	getrandom@0.2.17
	getrandom@0.4.3
	gio-sys@0.22.9
	gio@0.22.10
	glib-macros@0.22.9
	glib-sys@0.22.9
	glib@0.22.10
	glob@0.3.4
	gobject-sys@0.22.9
	hashbrown@0.14.5
	hashbrown@0.17.1
	heck@0.5.0
	hermit-abi@0.3.9
	hex@0.4.3
	indexmap@2.14.2
	inotify-sys@0.1.8
	inotify@0.11.5
	input-linux-sys@0.9.0
	input-linux@0.7.1
	io-lifetimes@1.0.11
	itertools@0.15.0
	itoa@1.0.18
	js-sys@0.3.106
	lazy_static@1.5.1
	libc@0.2.191
	libloading@0.8.9
	libudev-sys@0.1.4
	linux-cec-macros@0.2.1
	linux-cec-sys@0.1.0
	linux-cec@0.2.1
	linux-raw-sys@0.12.1
	log@0.4.34
	matchers@0.2.0
	memchr@2.8.3
	memoffset@0.9.1
	minimal-lexical@0.2.1
	mio@1.2.4
	nix@0.29.0
	nix@0.31.3
	nom@7.1.3
	ntapi@0.4.3
	num_enum@0.7.6
	num_enum_derive@0.7.6
	objc2-core-foundation@0.3.2
	objc2-encode@4.1.0
	objc2-foundation@0.3.2
	objc2-io-kit@0.3.2
	objc2-open-directory@0.3.2
	objc2@0.6.5
	once_cell@1.21.4
	ordered-multimap@0.7.3
	ordered-stream@0.2.0
	pathdiff@0.2.3
	pin-project-lite@0.2.17
	pkg-config@0.3.34
	prettyplease@0.3.0
	proc-macro-crate@3.5.0
	proc-macro2@1.0.107
	quote@1.0.47
	r-efi@6.0.0
	regex-automata@0.4.18
	regex-syntax@0.8.11
	regex@1.13.1
	rust-ini@0.21.3
	rustc-hash@2.1.3
	rustix@1.1.5
	rustversion@1.0.23
	serde@1.0.229
	serde_core@1.0.229
	serde_derive@1.0.229
	serde_json@1.0.154
	serde_repr@0.1.21
	serde_spanned@1.1.2
	sharded-slab@0.1.7
	shlex@2.0.1
	signal-hook-registry@1.4.8
	slab@0.4.12
	smallvec@1.16.4
	socket2@0.6.5
	speech-dispatcher-sys@0.7.0
	speech-dispatcher@0.16.0
	strum@0.28.0
	strum_macros@0.28.0
	syn@2.0.119
	syn@3.0.9
	sysinfo@0.39.6
	system-deps@9.0.1
	target-lexicon@0.13.5
	tempfile@3.27.0
	thiserror-impl@2.0.21
	thiserror@2.0.21
	thread_local@1.1.10
	tiny-keccak@2.0.2
	tinyvec@1.13.3
	tokio-macros@2.7.2
	tokio-stream@0.1.19
	tokio-util@0.7.20
	tokio@1.54.1
	toml@1.1.8+spec-1.1.0
	toml_datetime@1.1.2+spec-1.1.0
	toml_edit@0.25.17+spec-1.1.0
	toml_parser@1.1.5+spec-1.1.0
	toml_writer@1.1.3+spec-1.1.0
	tracing-attributes@0.1.31
	tracing-core@0.1.36
	tracing-subscriber@0.3.23
	tracing@0.1.44
	udev@0.9.3
	uds_windows@1.2.1
	unicode-ident@1.0.27
	uuid@1.29.0
	version-compare@0.2.1
	wasi@0.11.1+wasi-snapshot-preview1
	wasm-bindgen-macro-support@0.2.129
	wasm-bindgen-macro@0.2.129
	wasm-bindgen-shared@0.2.129
	wasm-bindgen@0.2.129
	winapi-i686-pc-windows-gnu@0.4.0
	winapi-x86_64-pc-windows-gnu@0.4.0
	winapi@0.3.9
	windows-collections@0.3.2
	windows-core@0.62.2
	windows-future@0.3.2
	windows-implement@0.60.2
	windows-interface@0.59.3
	windows-link@0.2.1
	windows-numerics@0.3.1
	windows-result@0.4.1
	windows-strings@0.5.1
	windows-sys@0.48.0
	windows-sys@0.61.2
	windows-targets@0.48.5
	windows-threading@0.2.1
	windows@0.62.2
	windows_aarch64_gnullvm@0.48.5
	windows_aarch64_msvc@0.48.5
	windows_i686_gnu@0.48.5
	windows_i686_msvc@0.48.5
	windows_x86_64_gnu@0.48.5
	windows_x86_64_gnullvm@0.48.5
	windows_x86_64_msvc@0.48.5
	winnow@1.0.4
	xdg@3.0.0
	zbus@6.1.0
	zbus_macros@6.1.0
	zbus_utils@6.0.0
	zbus_xml@6.0.0
	zcheapstr@1.1.0
	zmij@1.0.23
	zruntime@0.2.1
"

RUST_MIN_VER="1.95.0"

inherit cargo git-r3 systemd

DESCRIPTION="D-Bus service behind Steam's system settings and performance menu"
HOMEPAGE="https://gitlab.steamos.cloud/holo/steamos-manager"
SRC_URI="${CARGO_CRATE_URIS}"
# The server only hands out archives to browsers.
EGIT_REPO_URI="https://gitlab.steamos.cloud/holo/steamos-manager.git"
EGIT_COMMIT="2c51fc82eabc95f9a61235ca98d4a5249c14239f"

LICENSE="MIT"
# Dependent crate licenses
LICENSE+="
	Apache-2.0 Apache-2.0-with-LLVM-exceptions BSD CC0-1.0 ISC LGPL-2.1+
	MIT Unicode-3.0
"
SLOT="0"
KEYWORDS="arm64"

DEPEND="
	dev-libs/glib:2
	virtual/libudev:=
"
RDEPEND="
	${DEPEND}
	net-wireless/iw
	sys-apps/dbus
"
BDEPEND="virtual/pkgconfig"

PATCHES=( "${FILESDIR}" )

src_unpack() {
	git-r3_src_unpack
	cargo_src_unpack
}

src_configure() {
	cargo_src_configure --no-default-features
}

src_install() {
	exeinto /usr/lib
	doexe "$(cargo_target_dir)/steamos-manager"
	dobin "$(cargo_target_dir)/steamosctl"

	insinto /usr/share/dbus-1/interfaces
	doins data/interfaces/*.xml
	insinto /usr/share/dbus-1/system-services
	doins data/system/com.steampowered.SteamOSManager1.service
	insinto /usr/share/dbus-1/system.d
	doins data/system/com.steampowered.SteamOSManager1.conf
	insinto /usr/share/dbus-1/services
	doins data/user/com.steampowered.SteamOSManager1.service
	systemd_dounit data/system/steamos-manager.service
	systemd_douserunit data/user/steamos-manager.service
}
