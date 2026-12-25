# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit meson

COMMIT="0980a1decf26d34c9aa71cd0a4a0d25703a7a17f"
DESCRIPTION="VA-API driver for the video hardware in Qualcomm chips"
HOMEPAGE="https://github.com/radxa-pkg/qcom-va-driver"
SRC_URI="https://github.com/radxa-pkg/qcom-va-driver/archive/${COMMIT}.tar.gz -> ${P}.tar.gz"
S="${WORKDIR}/${PN}-${COMMIT}"

LICENSE="MIT"
SLOT="0"
KEYWORDS="arm64"

RDEPEND="
	media-libs/libva
	x11-libs/libdrm
"
DEPEND="${RDEPEND}"
BDEPEND="virtual/pkgconfig"

PATCHES=( "${FILESDIR}/01-encoder-stamp-input-buffers-at-the-configured-frame-rate.patch" )

src_configure() {
	local emesonargs=(
		-Dcdsp_vpp=disabled
		-Dgpu_copy=disabled
		-Dv4l2_symlink=false
		-Dvulkan_vpp=disabled
	)
	meson_src_configure
}
