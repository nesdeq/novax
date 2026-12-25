# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit meson

DESCRIPTION="Serves the files that Qualcomm DSPs request over FastRPC"
HOMEPAGE="https://github.com/linux-msm/hexagonrpc"
SRC_URI="https://github.com/linux-msm/hexagonrpc/archive/refs/tags/v${PV}.tar.gz -> ${P}.tar.gz"

LICENSE="GPL-3+"
SLOT="0"
KEYWORDS="arm64"

PATCHES=( "${FILESDIR}" )

src_install() {
	meson_src_install
	# The system starts it with its own unit, which attaches no client program
	rm -r "${ED}/usr/$(get_libdir)/systemd" "${ED}/usr/libexec" || die
}
