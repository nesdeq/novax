# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit toolchain-funcs

DESCRIPTION="What Steam's ARM client lacks: libXrandr, the processor's name, the button letters, a frame generation switch"
S="${WORKDIR}"

LICENSE="GPL-2"
SLOT="0"
KEYWORDS="arm64"

DEPEND="x11-libs/libXrandr"
RDEPEND="${DEPEND}"

src_compile() {
	$(tc-getCC) ${CPPFLAGS} ${CFLAGS} ${LDFLAGS} -shared -fPIC -Wall -o libsteam-preload.so \
		"${FILESDIR}/preload.c" -Wl,--no-as-needed -lXrandr || die
}

src_install() {
	dolib.so libsteam-preload.so
}
