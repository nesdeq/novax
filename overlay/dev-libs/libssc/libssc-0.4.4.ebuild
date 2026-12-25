# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit meson

DESCRIPTION="Reads the sensors behind the Qualcomm Sensor Core"
HOMEPAGE="https://codeberg.org/DylanVanAssche/libssc"
SRC_URI="https://codeberg.org/DylanVanAssche/libssc/archive/v${PV}.tar.gz -> ${P}.tar.gz"
S="${WORKDIR}/${PN}"

LICENSE="GPL-3+"
SLOT="0/2"
KEYWORDS="arm64"

DEPEND="
	>=dev-libs/glib-2.56:2
	dev-libs/protobuf-c:=
	>=net-libs/libqmi-1.33.4:=[qrtr]
"
RDEPEND="${DEPEND}"
BDEPEND="
	dev-libs/protobuf
	dev-libs/protobuf-c
	virtual/pkgconfig
"

PATCHES=( "${FILESDIR}" )
