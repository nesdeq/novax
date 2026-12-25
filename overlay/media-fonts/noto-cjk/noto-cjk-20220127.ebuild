# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit font

DESCRIPTION="Chinese, Japanese and Korean sans fonts, in regular and bold only"
HOMEPAGE="https://github.com/notofonts/noto-cjk"
BASE_URI="https://github.com/notofonts/noto-cjk/raw/Sans2.004/Sans/OTC"
SRC_URI="
	${BASE_URI}/NotoSansCJK-Regular.ttc -> ${P}-NotoSansCJK-Regular.ttc
	${BASE_URI}/NotoSansCJK-Bold.ttc -> ${P}-NotoSansCJK-Bold.ttc
"
S="${WORKDIR}"

LICENSE="OFL-1.1"
SLOT="0"
KEYWORDS="arm64"
RESTRICT="binchecks strip"

FONT_CONF=( "${FILESDIR}/70-noto-cjk.conf" )
FONT_SUFFIX="ttc"

src_unpack() {
	local file
	for file in ${A}; do
		cp "${DISTDIR}/${file}" "${file#"${P}-"}" || die
	done
}
