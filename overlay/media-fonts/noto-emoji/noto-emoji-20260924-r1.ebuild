# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit font

COMMIT=e20cbc2bbec1926686be9f9bee7d1d2cfa1fea0e

DESCRIPTION="Color emoji font"
HOMEPAGE="https://github.com/googlefonts/noto-emoji"
SRC_URI="https://github.com/googlefonts/noto-emoji/raw/${COMMIT}/2D/fonts/NotoColorEmoji.ttf -> ${P}.ttf"
S="${WORKDIR}"

LICENSE="OFL-1.1"
SLOT="0"
KEYWORDS="arm64"
RESTRICT="binchecks strip"

FONT_SUFFIX="ttf"

src_unpack() {
	cp "${DISTDIR}/${P}.ttf" NotoColorEmoji.ttf || die
}
