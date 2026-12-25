# Distributed under the terms of the GNU General Public License v2

EAPI=8

LLVM_COMPAT=( 23 )
RUST_MIN_VER="1.94.1"

inherit cargo llvm-r2

DESCRIPTION="The LAVD scheduler of sched_ext"
HOMEPAGE="https://github.com/sched-ext/scx"
SRC_URI="
	https://github.com/sched-ext/scx/archive/refs/tags/v${PV}.tar.gz -> scx-${PV}.tar.gz
	https://github.com/gentoo-crate-dist/scx/releases/download/v${PV}/scx-${PV}-crates.tar.xz
"
S="${WORKDIR}/scx-${PV}"

LICENSE="GPL-2"
# Dependent crate licenses
LICENSE+="
	Apache-2.0 BSD-2 BSD CC0-1.0 ISC MIT MPL-2.0 Unicode-3.0 ZLIB
"
SLOT="0"
KEYWORDS="arm64"

DEPEND="
	virtual/libelf:=
	virtual/zlib:=
"
RDEPEND="${DEPEND}"
BDEPEND="
	virtual/pkgconfig
	$(llvm_gen_dep '
		llvm-core/clang:${LLVM_SLOT}=[llvm_targets_BPF(-)]
	')
"

pkg_setup() {
	llvm-r2_pkg_setup
	rust_pkg_setup
}

src_configure() {
	cargo_src_configure --package scx_lavd
}

src_compile() {
	local -x BPF_CLANG=clang-${LLVM_SLOT}
	cargo_src_compile
}

src_install() {
	dobin "$(cargo_target_dir)/scx_lavd"
}
