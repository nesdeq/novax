# Distributed under the terms of the GNU General Public License v2

EAPI=8

PYTHON_COMPAT=( python3_{12..14} )

inherit meson python-any-r1

DESCRIPTION="Performance overlay for games and gamescope"
HOMEPAGE="https://github.com/flightlessmango/MangoHud"
# This archive includes the libraries that are linked statically.
SRC_URI="https://github.com/flightlessmango/MangoHud/releases/download/v${PV}/MangoHud-v${PV}-Source.tar.xz"
S="${WORKDIR}/MangoHud-v${PV}"

LICENSE="MIT Apache-2.0"
SLOT="0"
KEYWORDS="arm64"

RDEPEND="
	dev-libs/wayland
	media-libs/glfw
	media-libs/libglvnd[X]
	sys-apps/dbus
	x11-libs/libX11
	x11-libs/libxkbcommon
"
DEPEND="${RDEPEND}"
BDEPEND="
	$(python_gen_any_dep 'dev-python/mako[${PYTHON_USEDEP}]')
	dev-util/glslang
	virtual/pkgconfig
"

PATCHES=( "${FILESDIR}" )

python_check_deps() {
	python_has_version "dev-python/mako[${PYTHON_USEDEP}]"
}

src_configure() {
	local emesonargs=(
		-Dappend_libdir_mangohud=false
		-Dinclude_doc=false
		-Dmangoapp=true
		-Dmangohudctl=true
		-Dmangoplot=disabled
		-Dtests=disabled
		-Dwith_fex=true
		-Dwith_nvml=disabled
		-Dwith_xnvctrl=disabled
	)
	meson_src_configure
}
